#import <Foundation/Foundation.h>
#import <os/log.h>
#import "LVMConstants.h"

NS_ASSUME_NONNULL_BEGIN

static inline os_log_t LVMLog(void) {
    static os_log_t log = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        log = os_log_create(kLVMSubsystem, kLVMLogCategory);
    });
    return log;
}

NS_ASSUME_NONNULL_END
