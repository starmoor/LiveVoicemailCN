#import "LVMLocaleHelper.h"
#import <dlfcn.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <os/lock.h>

BOOL LVMIsChineseLocale(NSLocale * _Nullable locale) {
    NSString *ident = locale.localeIdentifier;
    return ident.length >= 2 && [ident.lowercaseString hasPrefix:@"zh"];
}

static NSString *LVMReadPrimaryAppleLanguage(void) {
    CFPropertyListRef langs = CFPreferencesCopyValue(
        CFSTR("AppleLanguages"),
        kCFPreferencesAnyApplication,
        kCFPreferencesCurrentUser,
        kCFPreferencesAnyHost
    );
    NSString *first = nil;
    if (langs && CFGetTypeID(langs) == CFArrayGetTypeID()) {
        NSArray *arr = (__bridge NSArray *)langs;
        if (arr.count > 0 && [arr[0] isKindOfClass:[NSString class]]) {
            first = [arr[0] copy];
        }
    }
    if (langs) {
        CFRelease(langs);
    }
    if (!first) {
        first = NSLocale.preferredLanguages.firstObject;
    }
    return first;
}

static BOOL LVMIsOnDeviceASRAvailableForLocale(NSLocale *locale) {
    if (!locale) {
        return NO;
    }

    static os_unfair_lock cacheLock = OS_UNFAIR_LOCK_INIT;
    static NSMutableDictionary<NSString *, NSNumber *> *cache = nil;
    NSString *key = locale.localeIdentifier ?: @"";

    os_unfair_lock_lock(&cacheLock);
    NSNumber *cached = cache[key];
    os_unfair_lock_unlock(&cacheLock);
    if (cached) {
        return cached.boolValue;
    }

    dlopen("/System/Library/Frameworks/Speech.framework/Speech", RTLD_LAZY);
    Class sfCls = objc_getClass("SFSpeechRecognizer");
    BOOL supported = YES; // Fail open if Speech.framework is unavailable
    if (sfCls) {
        id rec = ((id (*)(id, SEL, id))objc_msgSend)([sfCls alloc], sel_registerName("initWithLocale:"), locale);
        supported = rec ? ((BOOL (*)(id, SEL))objc_msgSend)(rec, sel_registerName("supportsOnDeviceRecognition")) : NO;
    }

    os_unfair_lock_lock(&cacheLock);
    if (!cache) {
        cache = [NSMutableDictionary dictionary];
    }
    cache[key] = @(supported);
    os_unfair_lock_unlock(&cacheLock);

    return supported;
}

NSLocale *LVMPreferredChineseASRLocale(void) {
    NSString *lang = LVMReadPrimaryAppleLanguage();
    if (!lang || ![lang.lowercaseString hasPrefix:@"zh"]) {
        return nil;
    }

    NSString *candidateId = @"zh_CN";
    NSString *lower = lang.lowercaseString;
    if ([lower containsString:@"hant"] || [lower containsString:@"-tw"] || [lower containsString:@"_tw"]) {
        candidateId = @"zh_TW";
    } else if ([lower containsString:@"-hk"] || [lower containsString:@"_hk"] || [lower containsString:@"-mo"] || [lower containsString:@"_mo"]) {
        candidateId = @"zh_HK";
    }

    NSLocale *candidate = [NSLocale localeWithLocaleIdentifier:candidateId];
    if (![candidateId isEqualToString:@"zh_CN"] && !LVMIsOnDeviceASRAvailableForLocale(candidate)) {
        // Fall back to zh_CN when zh_TW/zh_HK on-device ASR assets are not installed.
        return [NSLocale localeWithLocaleIdentifier:@"zh_CN"];
    }
    return candidate;
}
