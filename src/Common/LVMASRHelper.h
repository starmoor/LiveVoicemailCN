#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Returns YES if the task identifier corresponds to Live Voicemail call screening captions.
BOOL LVMIsCallScreeningIdentifier(NSString * _Nullable taskId);

/// Returns YES if the object's private `_taskIdentifier` ivar indicates call screening.
BOOL LVMIsCallScreeningObject(id _Nullable obj);

/// Patches VCAudioCaptions's `_locale` ivar directly (safe on `_captionsQueue` without
/// calling `self.locale`, which deadlocks via dispatch_sync). Handles MRC vs ARC ownership.
void LVMPatchVCAudioCaptionsLocaleIvar(id captionsObj, NSLocale *preferredLocale);

/// Remaps private voicemail taskHint (1004) to continuous Dictation (1) for Chinese
/// call screening recognition requests.
void LVMRemapSpeechRequestTaskHintIfNeeded(id _Nullable request,
                                           id _Nullable delegate,
                                           NSLocale * _Nullable recognizerLocale);

NS_ASSUME_NONNULL_END
