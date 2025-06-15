#import <Foundation/Foundation.h>
#import <dlfcn.h>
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
    os_log_debug(LVMLog(), "[LVM] AVCCaptionsConfig setLocale: %{public}@ -> %{public}@",
                 locale.localeIdentifier, effective.localeIdentifier);
    %orig(effective);
}

%end

%ctor {
    @autoreleasepool {
        LVMInstallLocaleGateHook();
        dlopen("/System/Library/PrivateFrameworks/AVConference.framework/AVConference", RTLD_LAZY);
        %init;
        os_log_info(LVMLog(), "[LVM] LVMCore loaded in callservicesd (preferred=%{public}@)",
                    LVMPreferredChineseASRLocale().localeIdentifier);
    }
}
