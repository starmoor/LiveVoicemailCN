#import <Foundation/Foundation.h>
#import <os/log.h>

NS_ASSUME_NONNULL_BEGIN

static inline os_log_t LVMLog(void) {
    static os_log_t log = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        log = os_log_create("com.starmoor.livevoicemailcn", "core");
    });
    return log;
}

NS_ASSUME_NONNULL_END
