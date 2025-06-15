#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Returns YES if the given locale represents a Chinese language variant (e.g. zh_CN, zh-Hans-CN).
BOOL LVMIsChineseLocale(NSLocale * _Nullable locale);

/// Returns the user's preferred Chinese NSLocale (e.g. zh_CN) when system language is Chinese,
/// or nil if the system language is not Chinese (leaving native behavior untouched).
NSLocale * _Nullable LVMPreferredChineseASRLocale(void);

NS_ASSUME_NONNULL_END
