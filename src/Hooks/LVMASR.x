#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#import "LVMLocaleHelper.h"
#import "LVMLog.h"

static const NSInteger kLVMSpeechTaskHintDictation = 1;

@interface VCAudioCaptions : NSObject
- (void)setLocale:(NSLocale *)locale;
- (BOOL)createRecognizer:(NSError **)error;
@end

@interface SFSpeechRecognitionRequest : NSObject
@property (nonatomic, assign) NSInteger taskHint;
@property (nonatomic, copy) NSString *taskIdentifier;
@end

@interface SFSpeechRecognizer : NSObject
@property (nonatomic, readonly, copy) NSLocale *locale;
- (id)recognitionTaskWithRequest:(SFSpeechRecognitionRequest *)request delegate:(id)delegate;
@end

static id LVMGetObjectIvar(id obj, const char *ivarName) {
    if (!obj) {
        return nil;
    }
    Ivar ivar = class_getInstanceVariable([obj class], ivarName);
    if (!ivar) {
        return nil;
    }
    const char *enc = ivar_getTypeEncoding(ivar);
    if (!enc || enc[0] != '@') {
        return nil;
    }
    return object_getIvar(obj, ivar);
}

static BOOL LVMSetObjectIvar(id obj, const char *ivarName, id value) {
    if (!obj) {
        return NO;
    }
    Ivar ivar = class_getInstanceVariable([obj class], ivarName);
    if (!ivar) {
        return NO;
    }
    const char *enc = ivar_getTypeEncoding(ivar);
    if (!enc || enc[0] != '@') {
        return NO;
    }
    object_setIvar(obj, ivar, value);
    return YES;
}

static BOOL LVMIsCallScreeningIdentifier(NSString * _Nullable taskId) {
    return [taskId isKindOfClass:[NSString class]] && [taskId.lowercaseString containsString:@"callscreening"];
}

static BOOL LVMIsCallScreeningObject(id obj) {
    return LVMIsCallScreeningIdentifier(LVMGetObjectIvar(obj, "_taskIdentifier"));
}

%hook VCAudioCaptions

- (void)setLocale:(NSLocale *)locale {
    NSLocale *preferred = LVMPreferredChineseASRLocale();
    NSLocale *effective = locale;
    if (preferred && LVMIsCallScreeningObject(self) && !LVMIsChineseLocale(locale)) {
        effective = preferred;
        os_log_debug(LVMLog(), "[LVM] VCAudioCaptions setLocale: %{public}@ -> %{public}@",
                     locale.localeIdentifier, effective.localeIdentifier);
    }
    %orig(effective);
}

- (BOOL)createRecognizer:(NSError **)error {
    // createRecognizer: already executes on _captionsQueue; never call self.locale (which uses
    // dispatch_sync on _captionsQueue and deadlocks). Read/write _locale ivar directly instead.
    NSLocale *preferred = LVMPreferredChineseASRLocale();
    if (preferred && LVMIsCallScreeningObject(self)) {
        id curObj = LVMGetObjectIvar(self, "_locale");
        NSLocale *cur = [curObj isKindOfClass:[NSLocale class]] ? (NSLocale *)curObj : nil;
        if (!LVMIsChineseLocale(cur)) {
            NSString *oldId = [cur.localeIdentifier copy];
            NSLocale *copied = [preferred copy];
            // VCAudioCaptions (AVConference) is MRC and releases _locale in dealloc.
            // Only manage manual +1 ownership when the class has no ARC strong ivar layout.
            BOOL isMRC = (class_getIvarLayout([self class]) == NULL);
            if (isMRC) {
                if (cur) {
                    CFRelease((__bridge CFTypeRef)cur);
                }
                LVMSetObjectIvar(self, "_locale", (__bridge id)CFRetain((__bridge CFTypeRef)copied));
            } else {
                LVMSetObjectIvar(self, "_locale", copied);
            }
            os_log_debug(LVMLog(), "[LVM] VCAudioCaptions createRecognizer: patched _locale %{public}@ -> %{public}@",
                         oldId, preferred.localeIdentifier);
        }
    }
    return %orig(error);
}

%end

%hook SFSpeechRecognizer

- (id)recognitionTaskWithRequest:(SFSpeechRecognitionRequest *)request delegate:(id)delegate {
    if (request && LVMIsChineseLocale(self.locale)) {
        NSString *reqTaskId = [request respondsToSelector:@selector(taskIdentifier)] ? request.taskIdentifier : nil;
        BOOL isCallScreening = LVMIsCallScreeningIdentifier(reqTaskId) || LVMIsCallScreeningObject(delegate);
        if (isCallScreening && request.taskHint != kLVMSpeechTaskHintDictation) {
            NSInteger origHint = request.taskHint;
            // On-device zh_CN ASR models (com.apple.siri.asr.assistant) do not include the private
            // voicemail task (hint 1004), causing "Failed to find task for recognizer".
            // Map to continuous Dictation (1), which supports streaming partial results + punctuation.
            request.taskHint = kLVMSpeechTaskHintDictation;
            os_log_debug(LVMLog(), "[LVM] SFSpeechRecognizer remapped taskHint %ld -> %ld (locale=%{public}@ taskId=%{public}@)",
                         (long)origHint, (long)kLVMSpeechTaskHintDictation, self.locale.localeIdentifier, reqTaskId);
        }
    }
    return %orig(request, delegate);
}

%end

%ctor {
    @autoreleasepool {
        // Ensure Speech.framework is loaded before Logos initializes %hook SFSpeechRecognizer.
        dlopen("/System/Library/Frameworks/Speech.framework/Speech", RTLD_LAZY);
        %init;
        os_log_info(LVMLog(), "[LVM] LVMASR loaded in avconferenced (preferred=%{public}@)",
                    LVMPreferredChineseASRLocale().localeIdentifier);
    }
}
