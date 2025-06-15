#import "LVMGateHook.h"
#import "LVMConstants.h"
#import "LVMLog.h"
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <stdatomic.h>
#import <stdlib.h>
#import <string.h>
#import <substrate.h>

static BOOL (*orig_TUCallScreeningEnabledForCurrentLocale)(void) = NULL;
static atomic_bool gGateHookFinished = false;

static BOOL hook_TUCallScreeningEnabledForCurrentLocale(void) {
    // Unconditionally bypass the locale/region gate so native Live Voicemail UI and
    // call screening remain available without changing system language or region.
    return YES;
}

static void LVMInstallWithHandle(void *handle) {
    static dispatch_once_t hookOnce;
    dispatch_once(&hookOnce, ^{
        void *sym = dlsym(handle, kLVMCallScreeningSymbol);
        if (!sym) {
            os_log_error(LVMLog(), "[LVM] %{public}s symbol not found in %{public}s",
                         kLVMCallScreeningSymbol, getprogname() ?: "unknown");
            atomic_store_explicit(&gGateHookFinished, true, memory_order_release);
            return;
        }
        MSHookFunction(sym, (void *)hook_TUCallScreeningEnabledForCurrentLocale,
                       (void **)&orig_TUCallScreeningEnabledForCurrentLocale);
        atomic_store_explicit(&gGateHookFinished, true, memory_order_release);
        os_log(LVMLog(), "[LVM] Hooked %{public}s in %{public}s",
               kLVMCallScreeningSymbol, getprogname() ?: "unknown");
    });
}

static void LVMInstallIfLoaded(void) {
    if (atomic_load_explicit(&gGateHookFinished, memory_order_acquire)) {
        return;
    }

    void *handle = dlopen(kLVMTelephonyUtilitiesPath, RTLD_LAZY | RTLD_NOLOAD);
    if (!handle) {
        return;
    }
    LVMInstallWithHandle(handle);
}

static void LVMImageAddedCallback(const struct mach_header *mh, intptr_t vmaddr_slide) {
    (void)vmaddr_slide;
    if (atomic_load_explicit(&gGateHookFinished, memory_order_acquire)) {
        return;
    }

    // Filter by image path before touching dlopen/dlsym so unrelated frameworks pay minimal cost.
    Dl_info info;
    if (!dladdr(mh, &info) || !info.dli_fname || !strstr(info.dli_fname, kLVMTelephonyUtilitiesSuffix)) {
        return;
    }
    LVMInstallIfLoaded();
}

void LVMInstallLocaleGateHook(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        LVMInstallIfLoaded();
        if (!atomic_load_explicit(&gGateHookFinished, memory_order_acquire)) {
            _dyld_register_func_for_add_image(LVMImageAddedCallback);
        }
    });
}
