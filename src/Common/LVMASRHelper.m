#import "LVMASRHelper.h"
#import "LVMConstants.h"
#import "LVMLocaleHelper.h"
#import "LVMLog.h"
#import <objc/message.h>
#import <objc/runtime.h>
#import <stdlib.h>
#import <string.h>

static Ivar LVMFindObjectIvar(id obj, const char *ivarName, Class * _Nullable outDeclaringClass) {
    if (!obj || !ivarName) {
        return NULL;
    }
    // Walk superclasses explicitly so we know the exact declaring class for ARC/MRC layout inspection.
    for (Class cls = object_getClass(obj); cls != Nil; cls = class_getSuperclass(cls)) {
        unsigned int count = 0;
        Ivar *ivars = class_copyIvarList(cls, &count);
        if (!ivars) {
            continue;
        }
        Ivar matched = NULL;
        for (unsigned int i = 0; i < count; i++) {
            const char *name = ivar_getName(ivars[i]);
            if (name && strcmp(name, ivarName) == 0) {
                matched = ivars[i];
                break;
            }
        }
        free(ivars);
        if (matched) {
            const char *enc = ivar_getTypeEncoding(matched);
            if (!enc || enc[0] != '@') {
                return NULL;
            }
            if (outDeclaringClass) {
                *outDeclaringClass = cls;
            }
            return matched;
        }
    }
    return NULL;
}

static id _Nullable LVMGetObjectIvar(id _Nullable obj, const char *ivarName) {
    Ivar ivar = LVMFindObjectIvar(obj, ivarName, NULL);
    return ivar ? object_getIvar(obj, ivar) : nil;
}

BOOL LVMIsCallScreeningIdentifier(NSString * _Nullable taskId) {
    return [taskId isKindOfClass:[NSString class]] &&
           [taskId.lowercaseString containsString:kLVMCallScreeningKeyword];
}

BOOL LVMIsCallScreeningObject(id _Nullable obj) {
    if (!obj) {
        return NO;
    }
    id taskId = LVMGetObjectIvar(obj, kLVMIvarTaskIdentifier);
    if (!taskId) {
        // Log once if VCAudioCaptions itself lost the expected _taskIdentifier ivar on a new iOS version.
        if ([NSStringFromClass(object_getClass(obj)) isEqualToString:@"VCAudioCaptions"] &&
            !LVMFindObjectIvar(obj, kLVMIvarTaskIdentifier, NULL)) {
            static dispatch_once_t warnOnce;
            dispatch_once(&warnOnce, ^{
                os_log_error(LVMLog(), "[LVM] VCAudioCaptions missing expected ivar %{public}s",
                             kLVMIvarTaskIdentifier);
            });
        }
        return NO;
    }
    return LVMIsCallScreeningIdentifier(taskId);
}

void LVMPatchVCAudioCaptionsLocaleIvar(id captionsObj, NSLocale *preferredLocale) {
    if (!captionsObj || !preferredLocale) {
        return;
    }

    Class declaringClass = Nil;
    Ivar localeIvar = LVMFindObjectIvar(captionsObj, kLVMIvarLocale, &declaringClass);
    if (!localeIvar || !declaringClass) {
        static dispatch_once_t warnOnce;
        dispatch_once(&warnOnce, ^{
            os_log_error(LVMLog(), "[LVM] %{public}@ missing expected object ivar %{public}s",
                         NSStringFromClass(object_getClass(captionsObj)), kLVMIvarLocale);
        });
        return;
    }

    id curObj = object_getIvar(captionsObj, localeIvar);
    NSLocale *cur = [curObj isKindOfClass:[NSLocale class]] ? (NSLocale *)curObj : nil;
    if (LVMIsChineseLocale(cur)) {
        return;
    }

    NSString *oldId = [cur.localeIdentifier copy];
    NSLocale *copied = [preferredLocale copy];

    // VCAudioCaptions (AVConference) is MRC and releases _locale in dealloc.
    // Only manage manual +1 ownership when the declaring class has no ARC strong ivar layout.
    BOOL isMRC = (class_getIvarLayout(declaringClass) == NULL);
    if (isMRC) {
        // Retain new value before releasing old value to avoid any transient dangling pointer.
        CFTypeRef retainedNew = CFRetain((__bridge CFTypeRef)copied);
        object_setIvar(captionsObj, localeIvar, (__bridge id)retainedNew);
        if (cur) {
            CFRelease((__bridge CFTypeRef)cur);
        }
    } else {
        object_setIvar(captionsObj, localeIvar, copied);
    }

    os_log(LVMLog(), "[LVM] VCAudioCaptions createRecognizer: patched _locale %{public}@ -> %{public}@ (mrc=%d)",
           oldId ?: @"(nil)", preferredLocale.localeIdentifier, isMRC ? 1 : 0);
}

void LVMRemapSpeechRequestTaskHintIfNeeded(id _Nullable request,
                                           id _Nullable delegate,
                                           NSLocale * _Nullable recognizerLocale) {
    if (!request || !LVMIsChineseLocale(recognizerLocale)) {
        return;
    }

    SEL taskIdSel = sel_registerName("taskIdentifier");
    NSString *reqTaskId = [request respondsToSelector:taskIdSel]
        ? ((id (*)(id, SEL))objc_msgSend)(request, taskIdSel)
        : nil;

    BOOL isCallScreening = LVMIsCallScreeningIdentifier(reqTaskId) || LVMIsCallScreeningObject(delegate);
    if (!isCallScreening) {
        return;
    }

    SEL getHintSel = sel_registerName("taskHint");
    SEL setHintSel = sel_registerName("setTaskHint:");
    if (![request respondsToSelector:getHintSel] || ![request respondsToSelector:setHintSel]) {
        os_log_error(LVMLog(), "[LVM] SFSpeechRecognitionRequest missing taskHint accessors");
        return;
    }

    NSInteger origHint = ((NSInteger (*)(id, SEL))objc_msgSend)(request, getHintSel);
    if (origHint == kLVMSpeechTaskHintDictation) {
        return;
    }

    // On-device zh_CN ASR models (com.apple.siri.asr.assistant) do not include the private
    // voicemail task (hint 1004), causing "Failed to find task for recognizer".
    // Map to continuous Dictation (1), which supports streaming partial results + punctuation.
    ((void (*)(id, SEL, NSInteger))objc_msgSend)(request, setHintSel, kLVMSpeechTaskHintDictation);
    os_log(LVMLog(), "[LVM] SFSpeechRecognizer remapped taskHint %ld -> %ld (locale=%{public}@ taskId=%{public}@)",
           (long)origHint, (long)kLVMSpeechTaskHintDictation,
           recognizerLocale.localeIdentifier, reqTaskId ?: @"(delegate)");
}
