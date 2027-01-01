package de.robv.android.xposed;

public abstract class XC_MethodHook {
    public static final class MethodHookParam {
        public Object thisObject;

        public Object getResult() {
            return null;
        }
    }

    protected void afterHookedMethod(MethodHookParam param) throws Throwable {
    }

    public class Unhook {
    }
}
