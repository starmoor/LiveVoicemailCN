#import <Foundation/Foundation.h>
#import "LVMGateHook.h"

%ctor {
    @autoreleasepool {
        LVMInstallLocaleGateHook();
    }
}
