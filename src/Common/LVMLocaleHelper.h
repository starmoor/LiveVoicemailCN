#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Returns YES if the given locale represents a Chinese language variant (e.g. zh_CN, zh-Hans-CN).
BOOL LVMIsChineseLocale(NSLocale * _Nullable locale);

/// Lightweight read of the user's primary AppleLanguages entry (safe for %ctor, no XPC/dlopen).
NSString * _Nullable LVMPrimaryAppleLanguage(void);

/// Returns the user's preferred Chinese NSLocale (e.g. zh_CN, zh_TW, zh_HK) when system language
/// is Chinese, or nil if the system language is not Chinese (leaving native behavior untouched).
/// Note: For Traditional Chinese variants, checks on-device ASR availability via Speech.framework
/// and falls back to zh_CN if unavailable; do NOT call from %ctor.
NSLocale * _Nullable LVMPreferredChineseASRLocale(void);

NS_ASSUME_NONNULL_END
