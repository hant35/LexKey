//
//  OKUI.h
//  OpenKey
//
//  Small AppKit building blocks for OpenKey's settings UI: grouped form
//  sections in the style of macOS System Settings, block based actions,
//  a shortcut recorder and the menu bar template icon.
//

#import <Cocoa/Cocoa.h>

NS_ASSUME_NONNULL_BEGIN

#ifdef __cplusplus
extern "C" {
#endif

typedef void (^OKActionBlock)(id sender);

#pragma mark - Hotkey data
/*
 * Hotkey data layout (shared with the engine, see Engine.h):
 *   bits 0-7   : virtual key code, 0xFE = no key (modifier-only shortcut)
 *   bit 8      : Control      bit 9 : Option
 *   bit 10     : Command      bit 11: Shift
 *   bit 15     : beep (switch key only, preserved by the recorder)
 *   bits 24-31 : character of the key, used for display only
 */
#define OK_HOTKEY_NO_KEY        0xFE
#define OK_HOTKEY_MODIFIER_MASK 0x0F00

/// "⌃⇧", "⌥Z", "⌘Space"... Empty string when nothing is set.
NSString* OKHotkeyString(int hotkey);

#pragma mark - Blocks
/// Runs `block` when the control sends its action. The block is retained by the control.
void OKOnAction(NSControl* control, OKActionBlock block);
/// Registers a block that refreshes `view` from the current settings.
void OKOnReload(NSView* view, dispatch_block_t block);
/// Calls every reload block registered in the view tree of `root`.
void OKReloadTree(NSView* root);

#pragma mark - Labels
NSTextField* OKLabel(NSString* text, NSFont* font, NSColor* color);
NSTextField* OKWrappingLabel(NSString* text, NSFont* font, NSColor* color, CGFloat maxWidth);

#pragma mark - Form
/// A setting row: title, optional subtitle and a trailing control.
@interface OKRowView : NSView
@property (nonatomic, strong, readonly) NSTextField* titleLabel;
@property (nonatomic, strong, readonly, nullable) NSTextField* subtitleLabel;
@property (nonatomic, strong, readonly, nullable) NSView* accessory;
@property (nonatomic, getter=isEnabled) BOOL enabled;
@end

OKRowView* OKRow(NSString* title, NSString* _Nullable subtitle, NSView* _Nullable accessory);
/// Same as OKRow but indented, for options that depend on the row above.
OKRowView* OKSubRow(NSString* title, NSString* _Nullable subtitle, NSView* _Nullable accessory);

/// Rounded group box holding rows separated by hairlines.
@interface OKGroupView : NSView
@end

/// Section = optional header + group of rows + optional footer.
NSView* OKSection(NSString* _Nullable header, NSArray<NSView*>* rows, NSString* _Nullable footer);

/// Switch bound to a getter/setter pair. Reloads itself through OKReloadTree.
NSSwitch* OKBoundSwitch(BOOL (^getter)(void), void (^setter)(BOOL on));
/// Switch bound to an integer NSUserDefaults key mirrored into an engine global.
NSSwitch* OKDefaultsSwitch(NSString* key, int* _Nullable global, void (^ _Nullable after)(BOOL on));

/// Vertical page used by every settings pane.
NSStackView* OKPage(NSArray<NSView*>* sections, CGFloat width);

#pragma mark - Shortcut recorder
/// Click to record a shortcut. Escape cancels, Delete clears the key.
/// Holding two or more modifiers and releasing them records a modifier-only shortcut.
@interface OKShortcutField : NSControl
@property (nonatomic) int hotkey;
@property (nonatomic, copy, nullable) void (^onChange)(int hotkey);
@end

#pragma mark - Images
/// Menu bar template icon: filled key with "V" for Vietnamese, outlined key with "E" for English.
NSImage* OKMenuBarIcon(BOOL vietnamese);
NSImage* _Nullable OKSymbol(NSString* name, NSString* _Nullable description);

#ifdef __cplusplus
}
#endif

NS_ASSUME_NONNULL_END
