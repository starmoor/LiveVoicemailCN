#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import "LVMASRHelper.h"
#import "LVMConstants.h"
#import "LVMLocaleHelper.h"
#import "LVMLog.h"

@interface VCAudioCaptions : NSObject
- (void)setLocale:(NSLocale *)locale;
- (BOOL)createRecognizer:(NSError **)error;
@end

@interface SFSpeechRecognitionRequest : NSObject
@end

@interface SFSpeechRecognizer : NSObject
@property (nonatomic, readonly, copy) NSLocale *locale;
- (id)recognitionTaskWithRequest:(SFSpeechRecognitionRequest *)request delegate:(id)delegate;
@end

%hook VCAudioCaptions

- (void)setLocale:(NSLocale *)locale {
    NSLocale *preferred = LVMPreferredChineseASRLocale();
    NSLocale *effective = locale;
    if (preferred && LVMIsCallScreeningObject(self) && !LVMIsChineseLocale(locale)) {
        effective = preferred;
        os_log(LVMLog(), "[LVM] VCAudioCaptions setLocale: %{public}@ -> %{public}@",
               locale.localeIdentifier ?: @"(nil)", effective.localeIdentifier);
    }
    %orig(effective);
}

- (BOOL)createRecognizer:(NSError **)error {
    NSLocale *preferred = LVMPreferredChineseASRLocale();
    if (preferred && LVMIsCallScreeningObject(self)) {
        LVMPatchVCAudioCaptionsLocaleIvar(self, preferred);
    }
    return %orig(error);
}

%end

%hook SFSpeechRecognizer

- (id)recognitionTaskWithRequest:(SFSpeechRecognitionRequest *)request delegate:(id)delegate {
    LVMRemapSpeechRequestTaskHintIfNeeded(request, delegate, self.locale);
    return %orig(request, delegate);
}

%end

%ctor {
    @autoreleasepool {
        // Ensure Speech.framework is loaded before Logos initializes %hook SFSpeechRecognizer.
        dlopen(kLVMSpeechFrameworkPath, RTLD_LAZY);
        %init;
        os_log(LVMLog(), "[LVM] LVMASR loaded in avconferenced (primaryLang=%{public}@)",
               LVMPrimaryAppleLanguage() ?: @"(nil)");
    }
}
