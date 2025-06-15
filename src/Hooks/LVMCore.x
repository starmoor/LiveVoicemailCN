#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import "LVMConstants.h"
#import "LVMGateHook.h"
#import "LVMLocaleHelper.h"
#import "LVMLog.h"

@interface AVCCaptionsConfig : NSObject
@property (nonatomic, retain) NSLocale *locale;
@end

%hook AVCCaptionsConfig

- (void)setLocale:(NSLocale *)locale {
    NSLocale *preferred = LVMPreferredChineseASRLocale();
    NSLocale *effective = (preferred && !LVMIsChineseLocale(locale)) ? preferred : locale;
    if (effective != locale) {
        os_log(LVMLog(), "[LVM] AVCCaptionsConfig setLocale: %{public}@ -> %{public}@ (cfg=%{public}@)",
               locale.localeIdentifier ?: @"(nil)", effective.localeIdentifier, self.description);
    } else {
        os_log_info(LVMLog(), "[LVM] AVCCaptionsConfig setLocale kept %{public}@ (preferred=%{public}@)",
                    locale.localeIdentifier ?: @"(nil)", preferred.localeIdentifier ?: @"(nil)");
    }
    %orig(effective);
}

%end

%ctor {
    @autoreleasepool {
        LVMInstallLocaleGateHook();
        dlopen(kLVMAVConferencePath, RTLD_LAZY);
        %init;
        os_log(LVMLog(), "[LVM] LVMCore loaded in callservicesd (primaryLang=%{public}@)",
               LVMPrimaryAppleLanguage() ?: @"(nil)");
    }
}
