//
//  OpenKeyManager.h
//  ModernKey
//
//  Created by Tuyen on 1/27/19.
//  Copyright © 2019 Tuyen Mai. All rights reserved.
//

#ifndef OpenKeyManager_h
#define OpenKeyManager_h

#import <Cocoa/Cocoa.h>

@interface OpenKeyManager : NSObject
+(BOOL)isInited;
+(BOOL)initEventTap;
+(BOOL)stopEventTap;
/// Turns the event tap back on after macOS disabled it.
+(void)reenableEventTap;
/// Repairs the event tap if macOS disabled or invalidated it. Returns YES if a repair was needed.
+(BOOL)ensureEventTapAlive;
/// PID of the process holding Secure Event Input (no event tap gets keys while it is on), 0 if none.
+(pid_t)secureInputPID;


+(void)showMessage:(NSWindow*)window message:(NSString*)msg subMsg:(NSString*)subMsg;

+(BOOL)quickConvert;
@end

#endif /* OpenKeyManager_h */
