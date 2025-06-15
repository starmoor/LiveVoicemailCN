#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Unified logging identifiers
static const char * const kLVMSubsystem = "com.starmoor.livevoicemailcn";
static const char * const kLVMLogCategory = "core";

// System framework paths & symbols
static const char * const kLVMTelephonyUtilitiesPath =
    "/System/Library/PrivateFrameworks/TelephonyUtilities.framework/TelephonyUtilities";
static const char * const kLVMTelephonyUtilitiesSuffix =
    "TelephonyUtilities.framework/TelephonyUtilities";
static const char * const kLVMCallScreeningSymbol = "TUCallScreeningEnabledForCurrentLocale";
static const char * const kLVMAVConferencePath =
    "/System/Library/PrivateFrameworks/AVConference.framework/AVConference";
static const char * const kLVMSpeechFrameworkPath =
    "/System/Library/Frameworks/Speech.framework/Speech";

// Private runtime contracts (iOS 17.2 verified)
static const char * const kLVMIvarTaskIdentifier = "_taskIdentifier";
static const char * const kLVMIvarLocale = "_locale";
static NSString * const kLVMCallScreeningKeyword = @"callscreening";

// SFSpeechRecognitionTaskHint values
static const NSInteger kLVMSpeechTaskHintDictation = 1;
static const NSInteger kLVMSpeechTaskHintVoicemail = 1004;

// Negative cache TTL (seconds) for on-device ASR availability checks
static const NSTimeInterval kLVMASRNegativeCacheTTL = 60.0;

NS_ASSUME_NONNULL_END
