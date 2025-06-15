#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import "LVMGateHook.h"

@interface AVCCaptionsConfig : NSObject
@property (nonatomic, retain) NSLocale *locale;
@end

@interface AVCAnsweringMachineConfiguration : NSObject
@property (nonatomic, retain) NSURL *announcementAsset;
@end

%hook AVCCaptionsConfig

- (void)setLocale:(NSLocale *)locale {
    os_log(LVMLog(), "[LVMCore] AVCCaptionsConfig setLocale: %{public}@", locale.localeIdentifier);
    %orig;
}

%end

%hook AVCAnsweringMachineConfiguration

- (void)setAnnouncementAsset:(NSURL *)announcementAsset {
    os_log(LVMLog(), "[LVMCore] AVCAnsweringMachineConfiguration setAnnouncementAsset: %{public}@", announcementAsset.path);
    %orig;
}

%end

%ctor {
    @autoreleasepool {
        LVMInstallLocaleGateHook();
        %init;

        // Diagnostic check on startup in callservicesd
        void *tu = dlopen("/System/Library/PrivateFrameworks/TelephonyUtilities.framework/TelephonyUtilities", RTLD_LAZY | RTLD_NOLOAD);
        if (tu) {
            typedef BOOL (*fn_id)(id);
            typedef BOOL (*fn_void)(void);
            fn_id pAct = (fn_id)dlsym(tu, "TUCallScreeningActivatable");
            fn_id pEn = (fn_id)dlsym(tu, "TUCallScreeningEnabled");
            fn_void pLoc = (fn_void)dlsym(tu, "TUCallScreeningEnabledForCurrentLocale");
            os_log(LVMLog(), "[LVMCore] startup gates: locale=%d activatable=%d enabled=%d",
                   pLoc ? pLoc() : -1,
                   pAct ? pAct(nil) : -1,
                   pEn ? pEn(nil) : -1);
        }
    }
}
