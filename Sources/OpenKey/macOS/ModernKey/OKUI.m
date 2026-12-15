//
//  OKUI.m
//  OpenKey
//

#import "OKUI.h"
#import <objc/runtime.h>
#include <Carbon/Carbon.h>

#pragma mark - Metrics

static const CGFloat kRowHInset = 14;
static const CGFloat kRowVInset = 9;
static const CGFloat kRowMinHeight = 40;
static const CGFloat kSubRowIndent = 22;
static const CGFloat kGroupRadius = 10;

#pragma mark - Hotkey string

NSString* OKHotkeyString(int hotkey) {
    NSMutableString* s = [NSMutableString string];
    if ((hotkey & ~0x8000) == 0) return s; //never set
    if (hotkey & 0x100) [s appendString:@"⌃"];
    if (hotkey & 0x200) [s appendString:@"⌥"];
    if (hotkey & 0x800) [s appendString:@"⇧"];
    if (hotkey & 0x400) [s appendString:@"⌘"];
    unsigned short keyCode = hotkey & 0xFF;
    unsigned short chr = (hotkey >> 24) & 0xFF;
    if (keyCode != OK_HOTKEY_NO_KEY) {
        if (keyCode == kVK_Space) {
            [s appendString:@"Space"];
        } else if (keyCode == kVK_Return) {
            [s appendString:@"↩"];
        } else if (keyCode == kVK_Tab) {
            [s appendString:@"⇥"];
        } else if (chr >= 0x21 && chr < 0x7F) {
            [s appendString:[[NSString stringWithFormat:@"%c", chr] uppercaseString]];
        } else {
            [s appendFormat:@"#%d", keyCode];
        }
    }
    return s;
}

#pragma mark - Blocks

@interface OKBlockTarget : NSObject
@property (nonatomic, copy) OKActionBlock block;
@end

@implementation OKBlockTarget
- (void)invoke:(id)sender {
    if (self.block) self.block(sender);
}
@end

static char kOKActionKey;
static char kOKReloadKey;

void OKOnAction(NSControl* control, OKActionBlock block) {
    OKBlockTarget* t = [OKBlockTarget new];
    t.block = block;
    objc_setAssociatedObject(control, &kOKActionKey, t, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    control.target = t;
    control.action = @selector(invoke:);
}

void OKOnReload(NSView* view, dispatch_block_t block) {
    NSMutableArray* blocks = objc_getAssociatedObject(view, &kOKReloadKey);
    if (!blocks) {
        blocks = [NSMutableArray array];
        objc_setAssociatedObject(view, &kOKReloadKey, blocks, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [blocks addObject:[block copy]];
    block();
}

void OKReloadTree(NSView* root) {
    NSArray* blocks = objc_getAssociatedObject(root, &kOKReloadKey);
    for (dispatch_block_t b in blocks) b();
    for (NSView* v in root.subviews) OKReloadTree(v);
}

#pragma mark - Colors

static NSColor* OKDynamicColor(NSColor* light, NSColor* dark) {
    return [NSColor colorWithName:nil dynamicProvider:^NSColor * _Nonnull(NSAppearance * _Nonnull appearance) {
        NSAppearanceName n = [appearance bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]];
        return [n isEqualToString:NSAppearanceNameDarkAqua] ? dark : light;
    }];
}

static NSColor* OKGroupFillColor(void) {
    static NSColor* c;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        c = OKDynamicColor([NSColor colorWithWhite:1 alpha:0.62], [NSColor colorWithWhite:1 alpha:0.045]);
    });
    return c;
}

static NSColor* OKGroupStrokeColor(void) {
    static NSColor* c;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        c = OKDynamicColor([NSColor colorWithWhite:0 alpha:0.07], [NSColor colorWithWhite:1 alpha:0.07]);
    });
    return c;
}

#pragma mark - Labels

NSTextField* OKLabel(NSString* text, NSFont* font, NSColor* color) {
    NSTextField* l = [NSTextField labelWithString:text ?: @""];
    l.font = font;
    l.textColor = color;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    return l;
}

NSTextField* OKWrappingLabel(NSString* text, NSFont* font, NSColor* color, CGFloat maxWidth) {
    NSTextField* l = [NSTextField wrappingLabelWithString:text ?: @""];
    l.font = font;
    l.textColor = color;
    l.selectable = NO;
    l.preferredMaxLayoutWidth = maxWidth;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    [l setContentCompressionResistancePriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationVertical];
    return l;
}

#pragma mark - Row

@implementation OKRowView {
    NSColor* _titleColor;
}

- (instancetype)initWithTitle:(NSString*)title subtitle:(NSString*)subtitle accessory:(NSView*)accessory indent:(CGFloat)indent {
    self = [super initWithFrame:NSZeroRect];
    if (!self) return nil;
    self.translatesAutoresizingMaskIntoConstraints = NO;
    _enabled = YES;
    _accessory = accessory;

    //rows live in a group that is 592pt wide (640pt pane minus page insets)
    CGFloat accessoryWidth = accessory ? accessory.fittingSize.width + 16 : 0;
    CGFloat textWidth = MAX(200, 592 - 2 * kRowHInset - indent - accessoryWidth);
    _titleLabel = OKWrappingLabel(title, [NSFont systemFontOfSize:13], NSColor.labelColor, textWidth);
    _titleColor = NSColor.labelColor;

    NSStackView* text = [NSStackView stackViewWithViews:@[_titleLabel]];
    text.orientation = NSUserInterfaceLayoutOrientationVertical;
    text.alignment = NSLayoutAttributeLeading;
    text.spacing = 2;
    text.translatesAutoresizingMaskIntoConstraints = NO;
    [text setHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationVertical];
    if (subtitle.length) {
        _subtitleLabel = OKWrappingLabel(subtitle, [NSFont systemFontOfSize:11], NSColor.secondaryLabelColor, textWidth);
        [text addArrangedSubview:_subtitleLabel];
    }
    [self addSubview:text];

    NSMutableArray* c = [NSMutableArray arrayWithArray:@[
        [text.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:kRowHInset + indent],
        [text.topAnchor constraintGreaterThanOrEqualToAnchor:self.topAnchor constant:kRowVInset],
        [text.bottomAnchor constraintLessThanOrEqualToAnchor:self.bottomAnchor constant:-kRowVInset],
        [text.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [self.heightAnchor constraintGreaterThanOrEqualToConstant:kRowMinHeight],
    ]];
    //shrink to the tallest of: minimum height, text, accessory
    NSLayoutConstraint* compact = [self.heightAnchor constraintEqualToConstant:0];
    compact.priority = NSLayoutPriorityFittingSizeCompression;
    [c addObject:compact];

    if (accessory) {
        accessory.translatesAutoresizingMaskIntoConstraints = NO;
        [accessory setContentHuggingPriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];
        [accessory setContentCompressionResistancePriority:NSLayoutPriorityRequired forOrientation:NSLayoutConstraintOrientationHorizontal];
        [self addSubview:accessory];
        [c addObjectsFromArray:@[
            [accessory.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-kRowHInset],
            [accessory.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [accessory.leadingAnchor constraintGreaterThanOrEqualToAnchor:text.trailingAnchor constant:16],
            [accessory.topAnchor constraintGreaterThanOrEqualToAnchor:self.topAnchor constant:6],
            [accessory.bottomAnchor constraintLessThanOrEqualToAnchor:self.bottomAnchor constant:-6],
        ]];
    } else {
        [c addObject:[text.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-kRowHInset]];
    }
    [NSLayoutConstraint activateConstraints:c];
    return self;
}

- (void)setEnabled:(BOOL)enabled {
    _enabled = enabled;
    self.titleLabel.textColor = enabled ? _titleColor : NSColor.tertiaryLabelColor;
    self.subtitleLabel.textColor = enabled ? NSColor.secondaryLabelColor : NSColor.tertiaryLabelColor;
    if ([self.accessory isKindOfClass:[NSControl class]]) {
        ((NSControl*)self.accessory).enabled = enabled;
    }
}

- (BOOL)isAccessibilityElement { return NO; }

@end

OKRowView* OKRow(NSString* title, NSString* subtitle, NSView* accessory) {
    OKRowView* r = [[OKRowView alloc] initWithTitle:title subtitle:subtitle accessory:accessory indent:0];
    if ([accessory isKindOfClass:[NSControl class]]) {
        accessory.accessibilityLabel = title;
    }
    return r;
}

OKRowView* OKSubRow(NSString* title, NSString* subtitle, NSView* accessory) {
    OKRowView* r = [[OKRowView alloc] initWithTitle:title subtitle:subtitle accessory:accessory indent:kSubRowIndent];
    if ([accessory isKindOfClass:[NSControl class]]) {
        accessory.accessibilityLabel = title;
    }
    return r;
}

#pragma mark - Group

@implementation OKGroupView {
    NSStackView* _stack;
}

- (instancetype)initWithRows:(NSArray<NSView*>*)rows {
    self = [super initWithFrame:NSZeroRect];
    if (!self) return nil;
    self.translatesAutoresizingMaskIntoConstraints = NO;
    _stack = [NSStackView stackViewWithViews:rows];
    _stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    _stack.spacing = 0;
    _stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_stack];
    NSMutableArray* c = [NSMutableArray arrayWithArray:@[
        [_stack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_stack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [_stack.topAnchor constraintEqualToAnchor:self.topAnchor],
        [_stack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
    ]];
    for (NSView* r in rows) {
        [c addObject:[r.widthAnchor constraintEqualToAnchor:_stack.widthAnchor]];
    }
    [NSLayoutConstraint activateConstraints:c];
    return self;
}

- (BOOL)isFlipped { return YES; }

- (void)layout {
    [super layout];
    [self setNeedsDisplay:YES];
}

- (void)drawRect:(NSRect)dirtyRect {
    NSRect r = NSInsetRect(self.bounds, 0.5, 0.5);
    NSBezierPath* p = [NSBezierPath bezierPathWithRoundedRect:r xRadius:kGroupRadius yRadius:kGroupRadius];
    [OKGroupFillColor() setFill];
    [p fill];
    [OKGroupStrokeColor() setStroke];
    p.lineWidth = 1;
    [p stroke];

    [[NSColor separatorColor] setFill];
    NSArray* rows = _stack.arrangedSubviews;
    for (NSUInteger i = 0; i + 1 < rows.count; i++) {
        NSView* row = rows[i];
        if (row.hidden) continue;
        NSRect f = [self convertRect:row.bounds fromView:row];
        CGFloat inset = kRowHInset;
        if ([rows[i + 1] isKindOfClass:[OKRowView class]]) {
            OKRowView* next = rows[i + 1];
            inset = [next convertRect:next.titleLabel.bounds fromView:next.titleLabel].origin.x;
            if (inset > kRowHInset + 1) inset = kRowHInset; //keep separators aligned for sub rows
        }
        CGFloat scale = self.window.backingScaleFactor ?: 2;
        NSRectFillUsingOperation(NSMakeRect(inset, NSMaxY(f) - 1.0 / scale, self.bounds.size.width - inset, 1.0 / scale), NSCompositingOperationSourceOver);
    }
}

@end

NSView* OKSection(NSString* header, NSArray<NSView*>* rows, NSString* footer) {
    NSMutableArray* views = [NSMutableArray array];
    NSTextField* h = nil;
    if (header.length) {
        h = OKLabel(header, [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold], NSColor.labelColor);
        h.accessibilityRole = NSAccessibilityStaticTextRole;
        [views addObject:h];
    }
    OKGroupView* group = [[OKGroupView alloc] initWithRows:rows];
    [views addObject:group];
    NSTextField* f = nil;
    if (footer.length) {
        f = OKWrappingLabel(footer, [NSFont systemFontOfSize:11], NSColor.secondaryLabelColor, 520);
        [views addObject:f];
    }
    NSStackView* s = [NSStackView stackViewWithViews:views];
    s.orientation = NSUserInterfaceLayoutOrientationVertical;
    s.alignment = NSLayoutAttributeLeading;
    s.spacing = 7;
    s.translatesAutoresizingMaskIntoConstraints = NO;
    if (h) [s setCustomSpacing:8 afterView:h];
    NSMutableArray* c = [NSMutableArray arrayWithObject:[group.widthAnchor constraintEqualToAnchor:s.widthAnchor]];
    if (h) [c addObject:[h.leadingAnchor constraintEqualToAnchor:s.leadingAnchor constant:4]];
    if (f) {
        [c addObject:[f.leadingAnchor constraintEqualToAnchor:s.leadingAnchor constant:4]];
        [c addObject:[f.trailingAnchor constraintLessThanOrEqualToAnchor:s.trailingAnchor constant:-4]];
    }
    [NSLayoutConstraint activateConstraints:c];
    return s;
}

#pragma mark - Switches

NSSwitch* OKBoundSwitch(BOOL (^getter)(void), void (^setter)(BOOL on)) {
    NSSwitch* sw = [[NSSwitch alloc] initWithFrame:NSZeroRect];
    sw.controlSize = NSControlSizeMini;
    sw.translatesAutoresizingMaskIntoConstraints = NO;
    __weak NSSwitch* weakSw = sw;
    OKOnAction(sw, ^(id sender) {
        setter(((NSSwitch*)sender).state == NSControlStateValueOn);
    });
    OKOnReload(sw, ^{
        weakSw.state = getter() ? NSControlStateValueOn : NSControlStateValueOff;
    });
    return sw;
}

NSSwitch* OKDefaultsSwitch(NSString* key, int* global, void (^after)(BOOL on)) {
    return OKBoundSwitch(^BOOL{
        return [[NSUserDefaults standardUserDefaults] integerForKey:key] != 0;
    }, ^(BOOL on) {
        [[NSUserDefaults standardUserDefaults] setInteger:on ? 1 : 0 forKey:key];
        if (global) *global = on ? 1 : 0;
        if (after) after(on);
    });
}

#pragma mark - Page

@interface OKFlippedView : NSView
@end
@implementation OKFlippedView
- (BOOL)isFlipped { return YES; }
@end

NSStackView* OKPage(NSArray<NSView*>* sections, CGFloat width) {
    NSStackView* page = [NSStackView stackViewWithViews:sections];
    page.orientation = NSUserInterfaceLayoutOrientationVertical;
    page.alignment = NSLayoutAttributeLeading;
    page.spacing = 22;
    page.edgeInsets = NSEdgeInsetsMake(20, 24, 24, 24);
    page.translatesAutoresizingMaskIntoConstraints = NO;
    NSMutableArray* c = [NSMutableArray array];
    for (NSView* s in sections) {
        [c addObject:[s.widthAnchor constraintEqualToAnchor:page.widthAnchor constant:-48]];
    }
    if (width > 0) [c addObject:[page.widthAnchor constraintEqualToConstant:width]];
    [NSLayoutConstraint activateConstraints:c];
    return page;
}

#pragma mark - Shortcut recorder

@implementation OKShortcutField {
    BOOL _recording;
    NSUInteger _peakModifiers;
    BOOL _keyPressedWhileRecording;
    NSTrackingArea* _tracking;
    BOOL _hover;
}

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        self.translatesAutoresizingMaskIntoConstraints = NO;
        [NSLayoutConstraint activateConstraints:@[
            [self.widthAnchor constraintEqualToConstant:132],
            [self.heightAnchor constraintEqualToConstant:24],
        ]];
        self.accessibilityRole = NSAccessibilityButtonRole;
        self.toolTip = @"Bấm để ghi phím tắt mới. Esc: huỷ · Delete: xoá phím tắt";
    }
    return self;
}

- (BOOL)acceptsFirstResponder { return self.enabled; }
- (BOOL)canBecomeKeyView { return self.enabled; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }

- (void)setHotkey:(int)hotkey {
    _hotkey = hotkey;
    [self setNeedsDisplay:YES];
    self.accessibilityValue = [self displayString];
}

- (NSString*)displayString {
    if (_recording) {
        NSString* mods = OKHotkeyString((int)(_peakModifiers & OK_HOTKEY_MODIFIER_MASK) | OK_HOTKEY_NO_KEY);
        return mods.length ? mods : @"Nhấn phím tắt…";
    }
    NSString* s = OKHotkeyString(_hotkey);
    return s.length ? s : @"Chưa đặt";
}

- (void)updateTrackingAreas {
    [super updateTrackingAreas];
    if (_tracking) [self removeTrackingArea:_tracking];
    _tracking = [[NSTrackingArea alloc] initWithRect:self.bounds
                                             options:NSTrackingMouseEnteredAndExited | NSTrackingActiveInKeyWindow
                                               owner:self userInfo:nil];
    [self addTrackingArea:_tracking];
}

- (void)mouseEntered:(NSEvent *)event { _hover = YES; [self setNeedsDisplay:YES]; }
- (void)mouseExited:(NSEvent *)event { _hover = NO; [self setNeedsDisplay:YES]; }

- (void)drawRect:(NSRect)dirtyRect {
    NSRect r = NSInsetRect(self.bounds, 0.5, 0.5);
    NSBezierPath* p = [NSBezierPath bezierPathWithRoundedRect:r xRadius:6 yRadius:6];
    NSColor* fill = _recording ? [NSColor.controlAccentColor colorWithAlphaComponent:0.12]
                               : (_hover && self.enabled ? NSColor.quaternaryLabelColor : NSColor.controlBackgroundColor);
    [fill setFill];
    [p fill];
    [(_recording ? NSColor.controlAccentColor : NSColor.separatorColor) setStroke];
    p.lineWidth = _recording ? 1.5 : 1;
    [p stroke];

    NSString* text = [self displayString];
    BOOL placeholder = _recording || OKHotkeyString(_hotkey).length == 0;
    NSColor* color = !self.enabled ? NSColor.tertiaryLabelColor
                   : (placeholder ? NSColor.secondaryLabelColor : NSColor.labelColor);
    NSMutableParagraphStyle* ps = [NSMutableParagraphStyle new];
    ps.alignment = NSTextAlignmentCenter;
    NSDictionary* attrs = @{
        NSFontAttributeName: placeholder && !_recording ? [NSFont systemFontOfSize:12] : [NSFont systemFontOfSize:12.5 weight:NSFontWeightMedium],
        NSForegroundColorAttributeName: color,
        NSParagraphStyleAttributeName: ps,
    };
    NSSize sz = [text sizeWithAttributes:attrs];
    NSRect tr = NSMakeRect(4, (self.bounds.size.height - sz.height) / 2, self.bounds.size.width - 8, sz.height);
    [text drawInRect:tr withAttributes:attrs];
}

- (void)drawFocusRingMask {
    NSBezierPath* p = [NSBezierPath bezierPathWithRoundedRect:self.bounds xRadius:6 yRadius:6];
    [p fill];
}

- (NSRect)focusRingMaskBounds { return self.bounds; }

- (void)mouseDown:(NSEvent *)event {
    if (!self.enabled) return;
    [self.window makeFirstResponder:self];
    [self startRecording];
}

- (void)startRecording {
    _recording = YES;
    _peakModifiers = 0;
    _keyPressedWhileRecording = NO;
    [self setNeedsDisplay:YES];
}

- (void)stopRecording {
    _recording = NO;
    _peakModifiers = 0;
    [self setNeedsDisplay:YES];
}

- (BOOL)resignFirstResponder {
    [self stopRecording];
    return [super resignFirstResponder];
}

static int OKModifierBits(NSEventModifierFlags flags) {
    int bits = 0;
    if (flags & NSEventModifierFlagControl) bits |= 0x100;
    if (flags & NSEventModifierFlagOption) bits |= 0x200;
    if (flags & NSEventModifierFlagCommand) bits |= 0x400;
    if (flags & NSEventModifierFlagShift) bits |= 0x800;
    return bits;
}

static int OKBitCount(int v) {
    int n = 0;
    for (; v; v &= v - 1) n++;
    return n;
}

- (void)commit:(int)value {
    int keep = _hotkey & 0x8000; //beep flag lives in the same integer for the switch key
    self.hotkey = (value & ~0x8000) | keep;
    [self stopRecording];
    if (self.onChange) self.onChange(self.hotkey);
}

- (BOOL)performKeyEquivalent:(NSEvent *)event {
    if (_recording && self.window.firstResponder == self) {
        [self keyDown:event];
        return YES;
    }
    return [super performKeyEquivalent:event];
}

- (void)keyDown:(NSEvent *)event {
    if (!_recording) {
        if (event.keyCode == kVK_Space || event.keyCode == kVK_Return) {
            [self startRecording];
        } else {
            [super keyDown:event];
        }
        return;
    }
    int mods = OKModifierBits(event.modifierFlags);
    if (mods == 0 && event.keyCode == kVK_Escape) {
        [self stopRecording];
        return;
    }
    if (mods == 0 && (event.keyCode == kVK_Delete || event.keyCode == kVK_ForwardDelete)) {
        [self commit:(int)0xFE0000FE];
        return;
    }
    if (mods == 0) {
        //a plain key would swallow normal typing
        NSBeep();
        return;
    }
    _keyPressedWhileRecording = YES;
    unsigned short keyCode = event.keyCode;
    unsigned short chr;
    if (keyCode == kVK_Space) {
        chr = kVK_Space; //legacy encoding used by older versions
    } else {
        NSString* c = event.charactersIgnoringModifiers.lowercaseString;
        chr = c.length ? (unsigned short)([c characterAtIndex:0] & 0xFF) : 0;
    }
    [self commit:((int)chr << 24) | mods | keyCode];
}

- (void)flagsChanged:(NSEvent *)event {
    if (!_recording) {
        [super flagsChanged:event];
        return;
    }
    int mods = OKModifierBits(event.modifierFlags);
    _peakModifiers |= mods;
    if (mods == 0) {
        if (!_keyPressedWhileRecording && OKBitCount((int)_peakModifiers) >= 2) {
            //modifier only shortcut such as ⌃⇧
            [self commit:(int)(0xFE0000FE & ~OK_HOTKEY_MODIFIER_MASK) | (int)_peakModifiers];
            return;
        }
        _peakModifiers = 0;
    }
    [self setNeedsDisplay:YES];
}

- (BOOL)accessibilityPerformPress {
    [self.window makeFirstResponder:self];
    [self startRecording];
    return YES;
}

- (NSString *)accessibilityLabel {
    return [super accessibilityLabel] ?: @"Phím tắt";
}

@end

#pragma mark - Images

NSImage* OKSymbol(NSString* name, NSString* description) {
    return [NSImage imageWithSystemSymbolName:name accessibilityDescription:description];
}

NSImage* OKMenuBarIcon(BOOL vietnamese) {
    //18x18pt template, drawn as vectors so it stays sharp on every display
    NSImage* img = [NSImage imageWithSize:NSMakeSize(18, 18) flipped:NO drawingHandler:^BOOL(NSRect rect) {
        NSRect key = NSMakeRect(1.5, 2, 15, 14);
        NSBezierPath* p = [NSBezierPath bezierPathWithRoundedRect:key xRadius:3.6 yRadius:3.6];
        NSString* letter = vietnamese ? @"V" : @"E";
        NSFont* font = [NSFont systemFontOfSize:10.5 weight:NSFontWeightHeavy];
        NSDictionary* attrs = @{NSFontAttributeName: font, NSForegroundColorAttributeName: NSColor.blackColor};
        NSSize sz = [letter sizeWithAttributes:attrs];
        NSPoint pt = NSMakePoint(NSMidX(key) - sz.width / 2, NSMidY(key) - sz.height / 2 + 0.3);
        if (vietnamese) {
            //filled key, letter knocked out
            [NSColor.blackColor setFill];
            [p fill];
            [NSGraphicsContext.currentContext saveGraphicsState];
            NSGraphicsContext.currentContext.compositingOperation = NSCompositingOperationDestinationOut;
            [letter drawAtPoint:pt withAttributes:attrs];
            [NSGraphicsContext.currentContext restoreGraphicsState];
        } else {
            //outlined key
            NSBezierPath* o = [NSBezierPath bezierPathWithRoundedRect:NSInsetRect(key, 0.75, 0.75) xRadius:3 yRadius:3];
            o.lineWidth = 1.5;
            [NSColor.blackColor setStroke];
            [o stroke];
            [letter drawAtPoint:pt withAttributes:attrs];
        }
        return YES;
    }];
    img.template = YES;
    img.accessibilityDescription = vietnamese ? @"LexKey: Tiếng Việt" : @"LexKey: English";
    return img;
}
