#import "LVMGateHook.h"
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <string.h>
#import <substrate.h>

static BOOL (*orig_TUCallScreeningEnabledForCurrentLocale)(void) = NULL;
static BOOL gGateHookInstalled = NO;

os_log_t LVMLog(void) {
    static os_log_t log = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        log = os_log_create("com.starmoor.livevoicemailcn", "core");
    });
    return log;
}

static BOOL hook_TUCallScreeningEnabledForCurrentLocale(void) {
    if (orig_TUCallScreeningEnabledForCurrentLocale && orig_TUCallScreeningEnabledForCurrentLocale()) {
        return YES;
    }
    return YES;
}

static void LVMInstallIfLoaded(void) {
    if (gGateHookInstalled) return;
    void *handle = dlopen("/System/Library/PrivateFrameworks/TelephonyUtilities.framework/TelephonyUtilities", RTLD_LAZY | RTLD_NOLOAD);
    if (!handle) return;

    void *sym = dlsym(handle, "TUCallScreeningEnabledForCurrentLocale");
    if (!sym) {
        os_log_error(LVMLog(), "[LVM] TUCallScreeningEnabledForCurrentLocale symbol not found");
        return;
    }

    gGateHookInstalled = YES;
    MSHookFunction(sym, (void *)hook_TUCallScreeningEnabledForCurrentLocale, (void **)&orig_TUCallScreeningEnabledForCurrentLocale);
    os_log(LVMLog(), "[LVM] Hooked TUCallScreeningEnabledForCurrentLocale in %{public}@", NSProcessInfo.processInfo.processName);
}

static void LVMImageAddedCallback(const struct mach_header *mh, intptr_t vmaddr_slide) {
    if (gGateHookInstalled) return;
    LVMInstallIfLoaded();
}

void LVMInstallLocaleGateHook(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        LVMInstallIfLoaded();
        if (!gGateHookInstalled) {
            _dyld_register_func_for_add_image(LVMImageAddedCallback);
        }
    });
}
