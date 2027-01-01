package com.s23u.customcard.sisfix;

import android.util.Log;
import de.robv.android.xposed.IXposedHookLoadPackage;
import de.robv.android.xposed.XC_MethodHook;
import de.robv.android.xposed.XC_MethodReplacement;
import de.robv.android.xposed.XposedBridge;
import de.robv.android.xposed.XposedHelpers;
import de.robv.android.xposed.callbacks.XC_LoadPackage;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

public class CustomCardSisHook implements IXposedHookLoadPackage {
    private static final String TAG = "CustomCardSisFix";
    private static final String TARGET_PKG = "com.samsung.android.smartsuggestions";

    @Override
    public void handleLoadPackage(XC_LoadPackage.LoadPackageParam lpparam) {
        if (!TARGET_PKG.equals(lpparam.packageName)) {
            return;
        }

        try {
            XposedHelpers.findAndHookMethod(
                "com.samsung.android.smartsuggestions.featureconfig.rune.Rune",
                lpparam.classLoader,
                "getSUPPORT_AI_SUGGESTION_CUSTOM_CARD_SIS_OFF",
                XC_MethodReplacement.returnConstant(Boolean.FALSE)
            );
            String msg = "Hooked Rune.getSUPPORT_AI_SUGGESTION_CUSTOM_CARD_SIS_OFF -> false";
            Log.i(TAG, msg);
            XposedBridge.log(TAG + ": " + msg);
        } catch (Throwable t) {
            Log.e(TAG, "Failed hooking Rune", t);
            XposedBridge.log(t);
        }

        try {
            XposedHelpers.findAndHookMethod(
                "com.samsung.android.smartsuggestions.feature.aisuggestion.aiagent.domain.usecase.CustomCardGenerationOrchestrator",
                lpparam.classLoader,
                "shouldUseSisServer",
                XC_MethodReplacement.returnConstant(Boolean.TRUE)
            );
            String msg = "Hooked CustomCardGenerationOrchestrator.shouldUseSisServer -> true";
            Log.i(TAG, msg);
            XposedBridge.log(TAG + ": " + msg);
        } catch (Throwable t) {
            Log.e(TAG, "Failed hooking CustomCardGenerationOrchestrator", t);
            XposedBridge.log(t);
        }

        try {
            XposedHelpers.findAndHookMethod(
                "com.samsung.android.smartsuggestions.feature.aisuggestion.documentrepository.data.repository.WeatherRepositoryImpl",
                lpparam.classLoader,
                "getWeatherHourly",
                new XC_MethodHook() {
                    @Override
                    protected void afterHookedMethod(MethodHookParam param) {
                        try {
                            Object res = param.getResult();
                            if (!(res instanceof List)) {
                                return;
                            }
                            List<?> list = (List<?>) res;
                            if (list.isEmpty()) {
                                return;
                            }
                            if (XposedHelpers.getObjectField(list.get(0), "s") != null) {
                                return;
                            }
                            Object secWeatherApi = XposedHelpers.getObjectField(param.thisObject, "weatherApi");
                            if (secWeatherApi == null) {
                                return;
                            }
                            Object weather = XposedHelpers.callMethod(secWeatherApi, "getWeatherApi");
                            if (weather == null) {
                                return;
                            }
                            Object obsObj = XposedHelpers.callMethod(weather, "getHourlyObservations");
                            if (!(obsObj instanceof List)) {
                                return;
                            }
                            List<?> obsList = (List<?>) obsObj;
                            if (obsList.isEmpty()) {
                                return;
                            }

                            Map<Long, Integer> probByEpoch = new HashMap<>();
                            for (Object obs : obsList) {
                                if (obs == null) {
                                    continue;
                                }
                                Object timeObj = XposedHelpers.callMethod(obs, "getTime");
                                Object precipObj = XposedHelpers.callMethod(obs, "getPrecipitation");
                                if (timeObj == null || precipObj == null) {
                                    continue;
                                }
                                Object epochObj = XposedHelpers.callMethod(timeObj, "getEpochTime");
                                Object probObj = XposedHelpers.callMethod(precipObj, "getProbability");
                                if (!(epochObj instanceof Long) || !(probObj instanceof Float)) {
                                    continue;
                                }
                                float probF = ((Float) probObj).floatValue();
                                if (probF >= 0f) {
                                    probByEpoch.put((Long) epochObj, Integer.valueOf(Math.round(probF)));
                                }
                            }

                            int filled = 0;
                            for (Object item : list) {
                                if (item == null) {
                                    continue;
                                }
                                if (XposedHelpers.getObjectField(item, "s") == null) {
                                    Object epochObj = XposedHelpers.getObjectField(item, "e");
                                    Integer prob = (epochObj instanceof Long) ? probByEpoch.get(epochObj) : null;
                                    if (prob != null) {
                                        XposedHelpers.setObjectField(item, "s", prob);
                                        filled++;
                                    }
                                }
                            }
                            Log.i(TAG, "Backfilled rainProbability for " + filled + "/" + list.size() + " hourly items");
                        } catch (Throwable t) {
                            Log.e(TAG, "Failed backfilling rainProbability", t);
                            XposedBridge.log(t);
                        }
                    }
                }
            );
            String msg = "Hooked WeatherRepositoryImpl.getWeatherHourly for rainProbability backfill";
            Log.i(TAG, msg);
            XposedBridge.log(TAG + ": " + msg);
        } catch (Throwable t) {
            Log.e(TAG, "Failed hooking WeatherRepositoryImpl.getWeatherHourly", t);
            XposedBridge.log(t);
        }
    }
}
