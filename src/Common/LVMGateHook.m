#import "LVMGateHook.h"
#import "LVMLog.h"
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <stdatomic.h>
#import <substrate.h>

static BOOL (*orig_TUCallScreeningEnabledForCurrentLocale)(void) = NULL;
static atomic_bool gGateHookInstalled = false;

static BOOL hook_TUCallScreeningEnabledForCurrentLocale(void) {
    if (orig_TUCallScreeningEnabledForCurrentLocale && orig_TUCallScreeningEnabledForCurrentLocale()) {
        return YES;
    }
    return YES;
}

static void LVMInstallIfLoaded(void) {
    if (atomic_load_explicit(&gGateHookInstalled, memory_order_acquire)) {
        return;
    }

    void *handle = dlopen("/System/Library/PrivateFrameworks/TelephonyUtilities.framework/TelephonyUtilities", RTLD_LAZY | RTLD_NOLOAD);
    if (!handle) {
        return;
    }

    static dispatch_once_t hookOnce;
    dispatch_once(&hookOnce, ^{
        void *sym = dlsym(handle, "TUCallScreeningEnabledForCurrentLocale");
        if (!sym) {
            os_log_error(LVMLog(), "[LVM] TUCallScreeningEnabledForCurrentLocale symbol not found");
            return;
        }
        MSHookFunction(sym, (void *)hook_TUCallScreeningEnabledForCurrentLocale, (void **)&orig_TUCallScreeningEnabledForCurrentLocale);
        atomic_store_explicit(&gGateHookInstalled, true, memory_order_release);
        os_log_info(LVMLog(), "[LVM] Hooked TUCallScreeningEnabledForCurrentLocale in %{public}@", NSProcessInfo.processInfo.processName);
    });
}

static void LVMImageAddedCallback(const struct mach_header *mh, intptr_t vmaddr_slide) {
    (void)mh;
    (void)vmaddr_slide;
    if (atomic_load_explicit(&gGateHookInstalled, memory_order_acquire)) {
        return;
    }
    LVMInstallIfLoaded();
}

void LVMInstallLocaleGateHook(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        LVMInstallIfLoaded();
        if (!atomic_load_explicit(&gGateHookInstalled, memory_order_acquire)) {
            _dyld_register_func_for_add_image(LVMImageAddedCallback);
        }
    });
}
