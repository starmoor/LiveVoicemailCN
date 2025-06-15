#import "LVMLocaleHelper.h"
#import "LVMConstants.h"
#import "LVMLog.h"
#import <dlfcn.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <os/lock.h>

@interface LVMASRCacheEntry : NSObject
@property (nonatomic, assign) BOOL supported;
@property (nonatomic, assign) CFAbsoluteTime timestamp;
@end

@implementation LVMASRCacheEntry
@end

BOOL LVMIsChineseLocale(NSLocale * _Nullable locale) {
    NSString *ident = locale.localeIdentifier;
    return ident.length >= 2 && [ident.lowercaseString hasPrefix:@"zh"];
}

NSString * _Nullable LVMPrimaryAppleLanguage(void) {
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
    static NSMutableDictionary<NSString *, LVMASRCacheEntry *> *cache = nil;
    NSString *key = locale.localeIdentifier ?: @"";
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();

    os_unfair_lock_lock(&cacheLock);
    LVMASRCacheEntry *entry = cache[key];
    BOOL cacheHit = NO;
    BOOL cachedValue = NO;
    if (entry) {
        // Positive availability is cached for process lifetime; negative results expire
        // after kLVMASRNegativeCacheTTL so newly downloaded assets or late daemon boot recover.
        if (entry.supported || (now - entry.timestamp) < kLVMASRNegativeCacheTTL) {
            cacheHit = YES;
            cachedValue = entry.supported;
        }
    }
    os_unfair_lock_unlock(&cacheLock);
    if (cacheHit) {
        return cachedValue;
    }

    dlopen(kLVMSpeechFrameworkPath, RTLD_LAZY);
    Class sfCls = objc_getClass("SFSpeechRecognizer");
    BOOL supported = YES; // Fail open if Speech.framework is unavailable
    if (sfCls) {
        id rec = ((id (*)(id, SEL, id))objc_msgSend)([sfCls alloc], sel_registerName("initWithLocale:"), locale);
        supported = rec ? ((BOOL (*)(id, SEL))objc_msgSend)(rec, sel_registerName("supportsOnDeviceRecognition")) : NO;
    } else {
        os_log_error(LVMLog(), "[LVM] SFSpeechRecognizer class unavailable; failing open for %{public}@", key);
    }

    LVMASRCacheEntry *newEntry = [[LVMASRCacheEntry alloc] init];
    newEntry.supported = supported;
    newEntry.timestamp = now;

    os_unfair_lock_lock(&cacheLock);
    if (!cache) {
        cache = [NSMutableDictionary dictionary];
    }
    cache[key] = newEntry;
    os_unfair_lock_unlock(&cacheLock);

    return supported;
}

NSLocale * _Nullable LVMPreferredChineseASRLocale(void) {
    NSString *lang = LVMPrimaryAppleLanguage();
    if (!lang || ![lang.lowercaseString hasPrefix:@"zh"]) {
        return nil;
    }

    // Check HK/MO before generic "hant" because iOS emits "zh-Hant-HK" / "zh-Hant-MO".
    NSString *candidateId = @"zh_CN";
    NSString *lower = lang.lowercaseString;
    if ([lower containsString:@"-hk"] || [lower containsString:@"_hk"] ||
        [lower containsString:@"-mo"] || [lower containsString:@"_mo"]) {
        candidateId = @"zh_HK";
    } else if ([lower containsString:@"hant"] || [lower containsString:@"-tw"] || [lower containsString:@"_tw"]) {
        candidateId = @"zh_TW";
    }

    NSLocale *candidate = [NSLocale localeWithLocaleIdentifier:candidateId];
    if (![candidateId isEqualToString:@"zh_CN"] && !LVMIsOnDeviceASRAvailableForLocale(candidate)) {
        os_log(LVMLog(), "[LVM] On-device ASR unavailable for %{public}@ (lang=%{public}@); falling back to zh_CN",
               candidateId, lang);
        return [NSLocale localeWithLocaleIdentifier:@"zh_CN"];
    }
    return candidate;
}
