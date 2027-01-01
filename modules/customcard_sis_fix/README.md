# S23U Custom Card SIS Fix (`com.s23u.customcard.sisfix`)

LSPosed / Vector module that enables Now Brief Custom Card generation on `SmartSuggestions 7.3.30.9` with One UI 8.5 (`SM-S918B`).

## Why Custom Cards fail without this module

1. `SmartSuggestions 7.3.30.9` ships with `Rune.SUPPORT_AI_SUGGESTION_CUSTOM_CARD_SIS_OFF` hardcoded to `true`. `CustomCardGenerationOrchestrator.shouldUseSisServer()` then returns `false`, skipping Samsung's SIS/SIVS cloud path and calling an internal Vertex AI dev client (`projects/frameworkai-dev/...`). Its service-account JSON is stripped to `""`, so prompt guard fails with a `NullPointerException` on `private_key` (`invalid_guard_response`).
2. Even after enabling SIS, Custom Cards require `com.samsung.android.intellivoiceservice` `1.3.10.26+` (available from Galaxy Store). The stock One UI 8.5 build (`1.2.25.32`) does not contain the `NOW_BRIEF_CARD_*` categories.
3. On One UI 8.5 Weather (`1.7.25.64`), `WeatherRepositoryImpl`'s fallback WPI2 hourly mapping leaves `rainProbability` (`Lzv/x0;.s`) as `null`, even though `SecWeatherApi` already receives `getPrecipitation().getProbability()`. Without it, the `weather_precipitation_probability` sub-block shows an error.

## What the module hooks

1. `Rune.getSUPPORT_AI_SUGGESTION_CUSTOM_CARD_SIS_OFF()` returns `false`.
2. `CustomCardGenerationOrchestrator.shouldUseSisServer()` returns `true`.
3. `WeatherRepositoryImpl.getWeatherHourly()` fills missing `Lzv/x0;.s` (`rainProbability`) values from `weatherApi.getWeatherApi().getHourlyObservations()`, matched by `epochTime` (`Lzv/x0;.e`).

## Requirements & install

1. Update **Samsung IntelliVoice Services** (`com.samsung.android.intellivoiceservice`) to **`1.3.10.26` or newer** from Galaxy Store.
2. Install `S23U_CustomCard_SIS_Fix_v1.0.apk`.
3. Open LSPosed / Vector Manager, enable **S23U Custom Card SIS Fix**, and select **`com.samsung.android.smartsuggestions`** in its scope.
4. Force-stop `com.samsung.android.smartsuggestions` and reopen Now Brief.

## Build locally

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\build_customcard_sis_fix.ps1
```

Outputs `releases\S23U_CustomCard_SIS_Fix_v1.0.apk` and `releases\SHA256SUMS_CustomCard_SIS_Fix_v1.0.txt`. You can pass `-KeystorePath`, `-KeystorePass`, `-KeyAlias`, and `-KeyPass` to sign with your own keystore; otherwise the script uses a temporary debug keystore in `$env:TEMP`.
