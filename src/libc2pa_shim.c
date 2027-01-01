/*
 * Standalone C JNI compatibility shim for libC2paDps.camera.samsung.so.
 *
 * Bridges VisualCloudCore's C2paLibV2 calls (enabled when
 * SEC_FLOATING_FEATURE_COMMON_CONFIG_AI_VERSION >= 20261) to the stock S23 Ultra
 * V1 library mounted at /system/lib64/libC2paDps_stock.camera.samsung.so.
 */

typedef __INT32_TYPE__ int32_t;

typedef const void* const* JNIEnv;
typedef void* jobject;
typedef void* jstring;
typedef void* jbyteArray;
typedef void* jobjectArray;
typedef int32_t jint;

extern void* dlopen(const char* filename, int flags);
extern void* dlsym(void* handle, const char* symbol);
extern const char* dlerror(void);
extern int __android_log_print(int prio, const char* tag, const char* fmt, ...);

#define JNIEXPORT __attribute__((visibility("default")))
#define RTLD_NOW_LOCAL 2 /* RTLD_NOW | RTLD_LOCAL on Android Bionic */

#define LOG_INFO 4
#define LOG_ERR  6
#define LOG_TAG  "C2paDpsShim"

/* Verified JNINativeInterface vtable slot indices (JDK/NDK jni.h) */
#define JNI_IDX_NEW_GLOBAL_REF    21
#define JNI_IDX_DELETE_GLOBAL_REF 22
#define JNI_IDX_DELETE_LOCAL_REF  23
#define JNI_IDX_NEW_LOCAL_REF     25
#define JNI_IDX_NEW_STRING_UTF    167

typedef jobject (*FnNewGlobalRef)(JNIEnv* env, jobject obj);
typedef void    (*FnDeleteGlobalRef)(JNIEnv* env, jobject globalRef);
typedef void    (*FnDeleteLocalRef)(JNIEnv* env, jobject localRef);
typedef jobject (*FnNewLocalRef)(JNIEnv* env, jobject ref);
typedef jstring (*FnNewStringUTF)(JNIEnv* env, const char* bytes);

static inline jobject jni_new_global_ref(JNIEnv* env, jobject obj) {
    if (!env || !*env || !obj) return 0;
    return ((FnNewGlobalRef)((*env)[JNI_IDX_NEW_GLOBAL_REF]))(env, obj);
}

static inline void jni_delete_global_ref(JNIEnv* env, jobject ref) {
    if (!env || !*env || !ref) return;
    ((FnDeleteGlobalRef)((*env)[JNI_IDX_DELETE_GLOBAL_REF]))(env, ref);
}

static inline void jni_delete_local_ref(JNIEnv* env, jobject ref) {
    if (!env || !*env || !ref) return;
    ((FnDeleteLocalRef)((*env)[JNI_IDX_DELETE_LOCAL_REF]))(env, ref);
}

static inline jobject jni_new_local_ref(JNIEnv* env, jobject ref) {
    if (!env || !*env || !ref) return 0;
    return ((FnNewLocalRef)((*env)[JNI_IDX_NEW_LOCAL_REF]))(env, ref);
}

static inline jstring jni_new_string_utf(JNIEnv* env, const char* s) {
    if (!env || !*env) return 0;
    return ((FnNewStringUTF)((*env)[JNI_IDX_NEW_STRING_UTF]))(env, s ? s : "");
}

/* Stock V1 JNI function signatures from VisualCloudCore C2paLib */
typedef jbyteArray (*FnCreateIngredientFromFd)(JNIEnv*, jobject, jint, jstring, jstring);
typedef jbyteArray (*FnCreateIngredientFromFile)(JNIEnv*, jobject, jstring);
typedef jstring    (*FnEmbedToFd)(JNIEnv*, jobject, jstring, jstring, jstring, jint, jstring, jstring, jstring, jobjectArray);
typedef jstring    (*FnEmbedToFile)(JNIEnv*, jobject, jstring, jstring, jstring, jstring, jstring, jobjectArray);
typedef jstring    (*FnIsC2paExist)(JNIEnv*, jobject, jstring);
typedef jstring    (*FnIsC2paExistFromFd)(JNIEnv*, jobject, jint, jstring);
typedef jstring    (*FnReadFromFdWithTrustCheck)(JNIEnv*, jobject, jstring, jstring, jstring, jint, jstring);
typedef jstring    (*FnReadFromFileWithTrustCheck)(JNIEnv*, jobject, jstring, jstring, jstring, jstring);

static const char kStockAbsPath[] = "/system/lib64/libC2paDps_stock.camera.samsung.so";
static const char kStockSoname[]  = "libC2paDps_stock.camera.samsung.so";

static int g_load_state = 0; /* 0=uninit, 1=loading, 2=ready, -1=failed */
static void* g_stock_handle = 0;

static FnCreateIngredientFromFd     g_createIngredientFromFd = 0;
static FnCreateIngredientFromFile   g_createIngredientFromFile = 0;
static FnEmbedToFd                  g_embedToFd = 0;
static FnEmbedToFile                g_embedToFile = 0;
static FnIsC2paExist                g_isC2paExist = 0;
static FnIsC2paExistFromFd          g_isC2paExistFromFd = 0;
static FnReadFromFdWithTrustCheck   g_readFromFdWithTrustCheck = 0;
static FnReadFromFileWithTrustCheck g_readFromFileWithTrustCheck = 0;

static volatile int g_trust_lock = 0;
static jobject g_trust_anchors = 0;
static jobject g_allowed_list  = 0;
static jobject g_trust_config  = 0;

static inline void trust_lock(void) {
    while (__atomic_test_and_set(&g_trust_lock, __ATOMIC_ACQUIRE)) {
#if defined(__aarch64__)
        __asm__ volatile("yield");
#endif
    }
}

static inline void trust_unlock(void) {
    __atomic_clear(&g_trust_lock, __ATOMIC_RELEASE);
}

static int stock_ensure_loaded(void) {
    for (;;) {
        int st = __atomic_load_n(&g_load_state, __ATOMIC_ACQUIRE);
        if (st == 2) return 0;
        if (st == -1) return -1;
        if (st == 1) {
#if defined(__aarch64__)
            __asm__ volatile("yield");
#endif
            continue;
        }

        int expected = 0;
        if (__atomic_compare_exchange_n(&g_load_state, &expected, 1, 0,
                                        __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE)) {
            void* h = dlopen(kStockAbsPath, RTLD_NOW_LOCAL);
            if (!h) {
                const char* err1 = dlerror();
                __android_log_print(LOG_ERR, LOG_TAG,
                                    "dlopen(%s) failed: %s; trying soname",
                                    kStockAbsPath, err1 ? err1 : "unknown");
                h = dlopen(kStockSoname, RTLD_NOW_LOCAL);
            }
            if (!h) {
                const char* err2 = dlerror();
                __android_log_print(LOG_ERR, LOG_TAG,
                                    "dlopen(%s) failed: %s",
                                    kStockSoname, err2 ? err2 : "unknown");
                __atomic_store_n(&g_load_state, -1, __ATOMIC_RELEASE);
                return -1;
            }

            g_stock_handle = h;
            g_createIngredientFromFd = (FnCreateIngredientFromFd)dlsym(
                h, "Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_createIngredientDataFromFd");
            g_createIngredientFromFile = (FnCreateIngredientFromFile)dlsym(
                h, "Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_createIngredientDataFromFile");
            g_embedToFd = (FnEmbedToFd)dlsym(
                h, "Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_embedToFd");
            g_embedToFile = (FnEmbedToFile)dlsym(
                h, "Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_embedToFile");
            g_isC2paExist = (FnIsC2paExist)dlsym(
                h, "Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_isC2paExist");
            g_isC2paExistFromFd = (FnIsC2paExistFromFd)dlsym(
                h, "Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_isC2paExistFromFd");
            g_readFromFdWithTrustCheck = (FnReadFromFdWithTrustCheck)dlsym(
                h, "Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_readFromFdWithTrustCheck");
            g_readFromFileWithTrustCheck = (FnReadFromFileWithTrustCheck)dlsym(
                h, "Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_readFromFileWithTrustCheck");

            if (!g_createIngredientFromFd || !g_createIngredientFromFile ||
                !g_embedToFd || !g_embedToFile ||
                !g_isC2paExist || !g_isC2paExistFromFd ||
                !g_readFromFdWithTrustCheck || !g_readFromFileWithTrustCheck) {
                __android_log_print(LOG_ERR, LOG_TAG,
                                    "Missing expected V1 JNI symbol in stock libC2paDps");
                __atomic_store_n(&g_load_state, -1, __ATOMIC_RELEASE);
                return -1;
            }

            __android_log_print(LOG_INFO, LOG_TAG,
                                "Loaded stock V1 C2PA library successfully");
            __atomic_store_n(&g_load_state, 2, __ATOMIC_RELEASE);
            return 0;
        }
    }
}

static void snapshot_trust_args(JNIEnv* env, jstring* out_a, jstring* out_l, jstring* out_c) {
    trust_lock();
    jobject a = jni_new_local_ref(env, g_trust_anchors);
    jobject l = jni_new_local_ref(env, g_allowed_list);
    jobject c = jni_new_local_ref(env, g_trust_config);
    trust_unlock();

    if (!a) a = jni_new_string_utf(env, "");
    if (!l) l = jni_new_string_utf(env, "");
    if (!c) c = jni_new_string_utf(env, "");

    *out_a = a;
    *out_l = l;
    *out_c = c;
}

static void release_trust_args(JNIEnv* env, jstring a, jstring l, jstring c) {
    jni_delete_local_ref(env, a);
    jni_delete_local_ref(env, l);
    jni_delete_local_ref(env, c);
}

/* ---- 8 V1 pass-through exports ---- */

JNIEXPORT jbyteArray
Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_createIngredientDataFromFd(
    JNIEnv* env, jobject thiz, jint fd, jstring mimeType, jstring extra) {
    if (stock_ensure_loaded() != 0) return 0;
    return g_createIngredientFromFd(env, thiz, fd, mimeType, extra);
}

JNIEXPORT jbyteArray
Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_createIngredientDataFromFile(
    JNIEnv* env, jobject thiz, jstring path) {
    if (stock_ensure_loaded() != 0) return 0;
    return g_createIngredientFromFile(env, thiz, path);
}

JNIEXPORT jstring
Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_embedToFd(
    JNIEnv* env, jobject thiz,
    jstring s1, jstring s2, jstring s3, jint fd,
    jstring s4, jstring s5, jstring s6, jobjectArray arr) {
    if (stock_ensure_loaded() != 0) return jni_new_string_utf(env, "");
    return g_embedToFd(env, thiz, s1, s2, s3, fd, s4, s5, s6, arr);
}

JNIEXPORT jstring
Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_embedToFile(
    JNIEnv* env, jobject thiz,
    jstring s1, jstring s2, jstring s3,
    jstring s4, jstring s5, jobjectArray arr) {
    if (stock_ensure_loaded() != 0) return jni_new_string_utf(env, "");
    return g_embedToFile(env, thiz, s1, s2, s3, s4, s5, arr);
}

JNIEXPORT jstring
Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_isC2paExist(
    JNIEnv* env, jobject thiz, jstring path) {
    if (stock_ensure_loaded() != 0) return jni_new_string_utf(env, "");
    return g_isC2paExist(env, thiz, path);
}

JNIEXPORT jstring
Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_isC2paExistFromFd(
    JNIEnv* env, jobject thiz, jint fd, jstring mimeType) {
    if (stock_ensure_loaded() != 0) return jni_new_string_utf(env, "");
    return g_isC2paExistFromFd(env, thiz, fd, mimeType);
}

JNIEXPORT jstring
Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_readFromFdWithTrustCheck(
    JNIEnv* env, jobject thiz,
    jstring anchors, jstring allowed, jstring config, jint fd, jstring mimeType) {
    if (stock_ensure_loaded() != 0) return jni_new_string_utf(env, "");
    return g_readFromFdWithTrustCheck(env, thiz, anchors, allowed, config, fd, mimeType);
}

JNIEXPORT jstring
Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_readFromFileWithTrustCheck(
    JNIEnv* env, jobject thiz,
    jstring anchors, jstring allowed, jstring config, jstring filePath) {
    if (stock_ensure_loaded() != 0) return jni_new_string_utf(env, "");
    return g_readFromFileWithTrustCheck(env, thiz, anchors, allowed, config, filePath);
}

/* ---- 4 V2 compatibility bridge exports ---- */

JNIEXPORT jstring
Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_enableTrustCheck(
    JNIEnv* env, jobject thiz,
    jstring anchors, jstring allowed, jstring config) {
    (void)thiz;
    stock_ensure_loaded();

    trust_lock();
    if (g_trust_anchors) {
        jni_delete_global_ref(env, g_trust_anchors);
        g_trust_anchors = 0;
    }
    if (g_allowed_list) {
        jni_delete_global_ref(env, g_allowed_list);
        g_allowed_list = 0;
    }
    if (g_trust_config) {
        jni_delete_global_ref(env, g_trust_config);
        g_trust_config = 0;
    }
    if (anchors) g_trust_anchors = jni_new_global_ref(env, anchors);
    if (allowed) g_allowed_list  = jni_new_global_ref(env, allowed);
    if (config)  g_trust_config  = jni_new_global_ref(env, config);
    trust_unlock();

    __android_log_print(LOG_INFO, LOG_TAG, "enableTrustCheck cached trust config -> Success");
    return jni_new_string_utf(env, "Success");
}

JNIEXPORT jstring
Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_readFromFd(
    JNIEnv* env, jobject thiz, jint fd, jstring mimeType) {
    if (stock_ensure_loaded() != 0) return jni_new_string_utf(env, "");
    jstring a = 0, l = 0, c = 0;
    snapshot_trust_args(env, &a, &l, &c);
    jstring res = g_readFromFdWithTrustCheck(env, thiz, a, l, c, fd, mimeType);
    release_trust_args(env, a, l, c);
    return res;
}

JNIEXPORT jstring
Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_readFromFile(
    JNIEnv* env, jobject thiz, jstring filePath) {
    if (stock_ensure_loaded() != 0) return jni_new_string_utf(env, "");
    jstring a = 0, l = 0, c = 0;
    snapshot_trust_args(env, &a, &l, &c);
    jstring res = g_readFromFileWithTrustCheck(env, thiz, a, l, c, filePath);
    release_trust_args(env, a, l, c);
    return res;
}

JNIEXPORT jstring
Java_com_samsung_android_visual_cloudcore_dps_service_binder_C2paLib_getVersion(
    JNIEnv* env, jobject thiz) {
    (void)thiz;
    return jni_new_string_utf(env, "1.0.0");
}
