//
//  OKSettingsWindowController.h
//  OpenKey
//
//  The single settings window: toolbar tabs for typing, macros,
//  the convert tool and system options.
//

#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, OKSettingsTab) {
    OKSettingsTabTyping = 0,
    OKSettingsTabMacro,
    OKSettingsTabConvert,
    OKSettingsTabSystem,
};

@interface OKSettingsWindowController : NSWindowController

+ (instancetype)shared;
/// The shared controller if it was created, without creating it.
+ (nullable instancetype)existing;

- (void)showTab:(OKSettingsTab)tab;
/// Re-reads every control from the current settings.
- (void)reload;

#ifdef DEBUG
/// Renders every tab in light and dark appearance as PNG files into `dir`.
+ (void)writeSnapshotsToDirectory:(NSString*)dir;
#endif

@end

NS_ASSUME_NONNULL_END
