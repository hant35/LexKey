//
//  OKSettingsWindowController.mm
//  OpenKey
//
//  Settings window built in code with Auto Layout (no storyboard), in the
//  style of macOS System Settings: toolbar tabs, grouped rows, switches,
//  SF Symbols, light and dark appearance.
//

#import "OKSettingsWindowController.h"
#import "OKUI.h"
#import "AppDelegate.h"
#import "OpenKeyManager.h"
#include "Engine.h"
#include "Macro.h"
#include "ConvertTool.h"
#include <Carbon/Carbon.h>

extern AppDelegate* appDelegate;
extern "C" void OnSpellCheckingChanged(void);
extern "C" NSString* ConvertUtil(NSString* str);

extern int vShowIconOnDock;
extern int vSendKeyStepByStep;
extern int vFixChromiumBrowser;
extern int vPerformLayoutCompat;
extern int vTempOffOpenKey;
extern int vOtherLanguage;

static const CGFloat kPaneWidth = 640;
static const CGFloat kPaneHeight = 600;

static NSString* const kPreviewSample = @"Bộ gõ tiếng Việt LexKey. xin chào các bạn!";

#pragma mark - Small helpers

static NSUserDefaults* Defaults(void) {
    return [NSUserDefaults standardUserDefaults];
}

static void SaveSwitchKey(void) {
    [Defaults() setInteger:vSwitchKeyStatus forKey:@"SwitchKeyStatus"];
}

static NSTextField* ValueLabel(NSString* text) {
    NSTextField* l = OKLabel(text, [NSFont systemFontOfSize:13], NSColor.secondaryLabelColor);
    return l;
}

static NSButton* PushButton(NSString* title, OKActionBlock block) {
    NSButton* b = [NSButton buttonWithTitle:title target:nil action:nil];
    b.bezelStyle = NSBezelStyleRounded;
    b.translatesAutoresizingMaskIntoConstraints = NO;
    OKOnAction(b, block);
    return b;
}

@interface OKFlippedClipView : NSClipView
@end
@implementation OKFlippedClipView
- (BOOL)isFlipped { return YES; }
@end

static NSScrollView* ScrollingPane(NSArray<NSView*>* sections) {
    NSStackView* page = OKPage(sections, kPaneWidth);
    NSView* doc = [[NSView alloc] initWithFrame:NSZeroRect];
    doc.translatesAutoresizingMaskIntoConstraints = NO;
    [doc addSubview:page];

    NSScrollView* scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(0, 0, kPaneWidth, kPaneHeight)];
    scroll.drawsBackground = NO;
    scroll.hasVerticalScroller = YES;
    scroll.autohidesScrollers = YES;
    scroll.borderType = NSNoBorder;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;

    //flipped clip view keeps short content pinned to the top
    NSClipView* clip = [OKFlippedClipView new];
    clip.drawsBackground = NO;
    scroll.contentView = clip;
    scroll.documentView = doc;

    [NSLayoutConstraint activateConstraints:@[
        [page.leadingAnchor constraintEqualToAnchor:doc.leadingAnchor],
        [page.trailingAnchor constraintEqualToAnchor:doc.trailingAnchor],
        [page.topAnchor constraintEqualToAnchor:doc.topAnchor],
        [page.bottomAnchor constraintEqualToAnchor:doc.bottomAnchor],
        [doc.leadingAnchor constraintEqualToAnchor:clip.leadingAnchor],
        [doc.trailingAnchor constraintEqualToAnchor:clip.trailingAnchor],
        [doc.topAnchor constraintEqualToAnchor:clip.topAnchor],
        [scroll.widthAnchor constraintEqualToConstant:kPaneWidth],
        [scroll.heightAnchor constraintEqualToConstant:kPaneHeight],
    ]];
    return scroll;
}

#pragma mark - Rounded container for the macro table

@interface OKRoundedContainer : NSView
@end

@implementation OKRoundedContainer
- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        self.wantsLayer = YES;
        self.layer.cornerRadius = 8;
        self.layer.masksToBounds = YES;
        self.layer.borderWidth = 1;
        self.translatesAutoresizingMaskIntoConstraints = NO;
    }
    return self;
}
- (BOOL)wantsUpdateLayer { return YES; }
- (void)updateLayer {
    self.layer.borderColor = NSColor.separatorColor.CGColor;
    self.layer.backgroundColor = NSColor.controlBackgroundColor.CGColor;
}
@end

@interface OKMacroTableView : NSTableView
@property (nonatomic, copy) dispatch_block_t onDelete;
@end

@implementation OKMacroTableView
- (void)keyDown:(NSEvent *)event {
    if ((event.keyCode == kVK_Delete || event.keyCode == kVK_ForwardDelete) && self.selectedRow >= 0 && self.onDelete) {
        self.onDelete();
        return;
    }
    [super keyDown:event];
}
@end

#pragma mark - Macro editor

@interface OKMacroEditor : NSObject <NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate, NSSearchFieldDelegate>
@property (nonatomic, weak) NSWindow* window;
@property (nonatomic, strong) NSView* view;
- (void)reloadData;
@end

@implementation OKMacroEditor {
    NSArray<NSArray<NSString*>*>* _all;
    NSArray<NSArray<NSString*>*>* _shown;
    OKMacroTableView* _table;
    NSSearchField* _search;
    NSTextField* _nameField;
    NSTextField* _contentField;
    NSButton* _saveButton;
    NSButton* _deleteButton;
    NSTextField* _countLabel;
    NSTextField* _emptyLabel;
}

- (instancetype)init {
    self = [super init];
    if (self) [self build];
    return self;
}

- (void)build {
    //options
    NSView* options = OKSection(@"Gõ tắt", @[
        OKRow(@"Bật gõ tắt", @"Gõ từ viết tắt rồi nhấn phím cách để thay bằng nội dung đầy đủ",
              OKDefaultsSwitch(@"UseMacro", &vUseMacro, nil)),
        OKRow(@"Gõ tắt cả khi đang ở chế độ English", nil,
              OKDefaultsSwitch(@"UseMacroInEnglishMode", &vUseMacroInEnglishMode, nil)),
        OKRow(@"Viết hoa theo từ viết tắt", @"ko → không · Ko → Không · KO → KHÔNG",
              OKDefaultsSwitch(@"vAutoCapsMacro", &vAutoCapsMacro, nil)),
    ], nil);

    //table header
    NSTextField* title = OKLabel(@"Bảng gõ tắt", [NSFont systemFontOfSize:13 weight:NSFontWeightSemibold], NSColor.labelColor);
    _countLabel = OKLabel(@"", [NSFont systemFontOfSize:12], NSColor.secondaryLabelColor);
    _search = [NSSearchField new];
    _search.placeholderString = @"Tìm từ gõ tắt";
    _search.delegate = self;
    _search.translatesAutoresizingMaskIntoConstraints = NO;
    _search.controlSize = NSControlSizeRegular;
    [_search.widthAnchor constraintEqualToConstant:200].active = YES;
    NSView* spacer = [NSView new];
    [spacer setContentHuggingPriority:1 forOrientation:NSLayoutConstraintOrientationHorizontal];
    NSStackView* header = [NSStackView stackViewWithViews:@[title, _countLabel, spacer, _search]];
    header.spacing = 8;
    header.translatesAutoresizingMaskIntoConstraints = NO;
    [header setCustomSpacing:6 afterView:title];
    [_countLabel.firstBaselineAnchor constraintEqualToAnchor:title.firstBaselineAnchor].active = YES;

    //table
    _table = [OKMacroTableView new];
    _table.style = NSTableViewStyleFullWidth;
    _table.usesAlternatingRowBackgroundColors = YES;
    _table.allowsMultipleSelection = NO;
    _table.allowsEmptySelection = YES;
    _table.columnAutoresizingStyle = NSTableViewLastColumnOnlyAutoresizingStyle;
    _table.rowHeight = 24;
    _table.intercellSpacing = NSMakeSize(10, 0);
    _table.gridStyleMask = NSTableViewGridNone;
    NSTableColumn* c1 = [[NSTableColumn alloc] initWithIdentifier:@"name"];
    c1.title = @"Viết tắt";
    c1.width = 150;
    c1.minWidth = 80;
    NSTableColumn* c2 = [[NSTableColumn alloc] initWithIdentifier:@"content"];
    c2.title = @"Nội dung";
    c2.width = 400;
    c2.minWidth = 120;
    [_table addTableColumn:c1];
    [_table addTableColumn:c2];
    _table.dataSource = self;
    _table.delegate = self;
    __weak OKMacroEditor* weakSelf = self;
    _table.onDelete = ^{ [weakSelf deleteSelected]; };

    NSScrollView* tableScroll = [NSScrollView new];
    tableScroll.documentView = _table;
    tableScroll.hasVerticalScroller = YES;
    tableScroll.autohidesScrollers = YES;
    tableScroll.borderType = NSNoBorder;
    tableScroll.drawsBackground = NO;
    tableScroll.translatesAutoresizingMaskIntoConstraints = NO;

    OKRoundedContainer* box = [OKRoundedContainer new];
    [box addSubview:tableScroll];
    _emptyLabel = OKWrappingLabel(@"Chưa có từ gõ tắt nào.\nNhập từ viết tắt và nội dung ở bên dưới rồi bấm Thêm.",
                                  [NSFont systemFontOfSize:12], NSColor.secondaryLabelColor, 360);
    _emptyLabel.alignment = NSTextAlignmentCenter;
    [box addSubview:_emptyLabel];
    [NSLayoutConstraint activateConstraints:@[
        [tableScroll.leadingAnchor constraintEqualToAnchor:box.leadingAnchor],
        [tableScroll.trailingAnchor constraintEqualToAnchor:box.trailingAnchor],
        [tableScroll.topAnchor constraintEqualToAnchor:box.topAnchor],
        [tableScroll.bottomAnchor constraintEqualToAnchor:box.bottomAnchor],
        [_emptyLabel.centerXAnchor constraintEqualToAnchor:box.centerXAnchor],
        [_emptyLabel.centerYAnchor constraintEqualToAnchor:box.centerYAnchor constant:10],
        [box.heightAnchor constraintGreaterThanOrEqualToConstant:150],
    ]];
    [box setContentHuggingPriority:1 forOrientation:NSLayoutConstraintOrientationVertical];

    //editor
    _nameField = [NSTextField textFieldWithString:@""];
    _nameField.placeholderString = @"Viết tắt, ví dụ: vn";
    _nameField.delegate = self;
    _nameField.translatesAutoresizingMaskIntoConstraints = NO;
    _nameField.accessibilityLabel = @"Từ viết tắt";
    [_nameField.widthAnchor constraintEqualToConstant:150].active = YES;
    _contentField = [NSTextField textFieldWithString:@""];
    _contentField.placeholderString = @"Nội dung, ví dụ: Việt Nam";
    _contentField.delegate = self;
    _contentField.translatesAutoresizingMaskIntoConstraints = NO;
    _contentField.accessibilityLabel = @"Nội dung gõ tắt";
    _saveButton = PushButton(@"Thêm", ^(id sender) { [weakSelf save]; });
    _saveButton.keyEquivalent = @"\r";
    [_saveButton.widthAnchor constraintGreaterThanOrEqualToConstant:96].active = YES;
    NSStackView* editor = [NSStackView stackViewWithViews:@[_nameField, _contentField, _saveButton]];
    editor.spacing = 8;
    editor.translatesAutoresizingMaskIntoConstraints = NO;

    //bottom bar
    _deleteButton = PushButton(@"Xoá", ^(id sender) { [weakSelf deleteSelected]; });
    _deleteButton.image = OKSymbol(@"trash", @"Xoá");
    _deleteButton.imagePosition = NSImageLeading;
    _deleteButton.toolTip = @"Xoá từ gõ tắt đang chọn (phím Delete)";
    NSButton* newButton = PushButton(@"Mới", ^(id sender) { [weakSelf clearEditor]; });
    newButton.image = OKSymbol(@"plus", @"Mới");
    newButton.imagePosition = NSImageLeading;
    newButton.toolTip = @"Bỏ chọn và nhập từ gõ tắt mới";
    NSButton* importButton = PushButton(@"Nhập từ tệp…", ^(id sender) { [weakSelf importFile]; });
    NSButton* exportButton = PushButton(@"Xuất ra tệp…", ^(id sender) { [weakSelf exportFile]; });
    NSView* spacer2 = [NSView new];
    [spacer2 setContentHuggingPriority:1 forOrientation:NSLayoutConstraintOrientationHorizontal];
    NSStackView* bottom = [NSStackView stackViewWithViews:@[newButton, _deleteButton, spacer2, importButton, exportButton]];
    bottom.spacing = 8;
    bottom.translatesAutoresizingMaskIntoConstraints = NO;

    NSStackView* page = OKPage(@[options, header, box, editor, bottom], 0);
    page.spacing = 10;
    [page setCustomSpacing:24 afterView:options];
    [page setCustomSpacing:16 afterView:editor];

    NSView* root = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, kPaneWidth, kPaneHeight)];
    root.translatesAutoresizingMaskIntoConstraints = NO;
    [root addSubview:page];
    [NSLayoutConstraint activateConstraints:@[
        [root.widthAnchor constraintEqualToConstant:kPaneWidth],
        [root.heightAnchor constraintEqualToConstant:kPaneHeight],
        [page.leadingAnchor constraintEqualToAnchor:root.leadingAnchor],
        [page.trailingAnchor constraintEqualToAnchor:root.trailingAnchor],
        [page.topAnchor constraintEqualToAnchor:root.topAnchor],
        [page.bottomAnchor constraintEqualToAnchor:root.bottomAnchor],
    ]];
    self.view = root;
    [self reloadData];
}

- (void)reloadData {
    vector<vector<Uint32>> keys;
    vector<string> texts, contents;
    getAllMacro(keys, texts, contents);
    NSMutableArray* all = [NSMutableArray arrayWithCapacity:texts.size()];
    for (size_t i = 0; i < texts.size(); i++) {
        NSString* n = [NSString stringWithUTF8String:texts[i].c_str()] ?: @"";
        NSString* c = [NSString stringWithUTF8String:contents[i].c_str()] ?: @"";
        [all addObject:@[n, c]];
    }
    _all = all;
    [self applyFilter];
}

- (void)applyFilter {
    NSString* q = [_search.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    if (q.length) {
        NSStringCompareOptions o = NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch;
        _shown = [_all filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSArray* m, NSDictionary* b) {
            return [m[0] rangeOfString:q options:o].location != NSNotFound || [m[1] rangeOfString:q options:o].location != NSNotFound;
        }]];
    } else {
        _shown = _all;
    }
    [_table reloadData];
    _countLabel.stringValue = q.length ? [NSString stringWithFormat:@"%lu / %lu mục", (unsigned long)_shown.count, (unsigned long)_all.count]
                                       : [NSString stringWithFormat:@"%lu mục", (unsigned long)_all.count];
    _emptyLabel.hidden = _all.count > 0;
    _table.usesAlternatingRowBackgroundColors = _all.count > 0;
    [self updateButtons];
}

- (void)updateButtons {
    NSString* name = _nameField.stringValue;
    BOOL exists = name.length && hasMacro(string(name.UTF8String));
    _saveButton.title = exists ? @"Lưu" : @"Thêm";
    _saveButton.enabled = name.length > 0 && _contentField.stringValue.length > 0;
    _deleteButton.enabled = _table.selectedRow >= 0 || exists;
}

- (void)persist {
    vector<Byte> data;
    getMacroSaveData(data);
    [Defaults() setObject:[NSData dataWithBytes:data.data() length:data.size()] forKey:@"macroData"];
}

- (void)selectName:(NSString*)name {
    NSUInteger idx = [_shown indexOfObjectPassingTest:^BOOL(NSArray* m, NSUInteger i, BOOL* stop) {
        return [m[0] isEqualToString:name];
    }];
    if (idx != NSNotFound) {
        [_table selectRowIndexes:[NSIndexSet indexSetWithIndex:idx] byExtendingSelection:NO];
        [_table scrollRowToVisible:idx];
    }
}

- (void)save {
    NSString* name = [_nameField.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    NSString* content = _contentField.stringValue;
    if (!name.length || !content.length) {
        NSBeep();
        return;
    }
    addMacro(string(name.UTF8String), string(content.UTF8String));
    [self persist];
    [self reloadData];
    [self clearEditor];
    [self.window makeFirstResponder:_nameField];
}

- (void)clearEditor {
    _nameField.stringValue = @"";
    _contentField.stringValue = @"";
    [_table deselectAll:nil];
    [self updateButtons];
    [self.window makeFirstResponder:_nameField];
}

- (void)deleteSelected {
    NSString* name = nil;
    if (_table.selectedRow >= 0 && _table.selectedRow < (NSInteger)_shown.count) {
        name = _shown[_table.selectedRow][0];
    } else if (_nameField.stringValue.length) {
        name = _nameField.stringValue;
    }
    if (!name.length) {
        NSBeep();
        return;
    }
    NSInteger row = _table.selectedRow;
    if (deleteMacro(string(name.UTF8String))) {
        [self persist];
        [self reloadData];
        _nameField.stringValue = @"";
        _contentField.stringValue = @"";
        //keep the selection near the removed row so several items can be removed in a row
        if (_shown.count && row >= 0) {
            NSInteger next = MIN(row, (NSInteger)_shown.count - 1);
            [_table selectRowIndexes:[NSIndexSet indexSetWithIndex:next] byExtendingSelection:NO];
        }
        [self updateButtons];
    }
}

- (void)importFile {
    NSOpenPanel* panel = [NSOpenPanel openPanel];
    panel.message = @"Chọn tệp dữ liệu gõ tắt (.txt)";
    panel.canChooseFiles = YES;
    panel.canChooseDirectories = NO;
    panel.allowsMultipleSelection = NO;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    panel.allowedFileTypes = @[@"txt"];
#pragma clang diagnostic pop
    [panel beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse result) {
        if (result != NSModalResponseOK) return;
        NSString* path = panel.URL.path;
        void (^load)(bool) = ^(bool append) {
            readFromFile(string(path.UTF8String), append);
            [self persist];
            [self reloadData];
        };
        if (self->_all.count == 0) {
            load(true);
            return;
        }
        NSAlert* alert = [NSAlert new];
        alert.messageText = @"Nhập dữ liệu gõ tắt";
        alert.informativeText = [NSString stringWithFormat:@"Bảng hiện có %lu mục. Bạn muốn gộp dữ liệu mới vào bảng, hay thay thế toàn bộ?", (unsigned long)self->_all.count];
        [alert addButtonWithTitle:@"Gộp vào bảng"];
        [alert addButtonWithTitle:@"Thay thế"];
        [alert addButtonWithTitle:@"Huỷ"];
        dispatch_async(dispatch_get_main_queue(), ^{
            [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse code) {
                if (code == NSAlertFirstButtonReturn) load(true);
                else if (code == NSAlertSecondButtonReturn) load(false);
            }];
        });
    }];
}

- (void)exportFile {
    NSSavePanel* panel = [NSSavePanel savePanel];
    panel.canCreateDirectories = YES;
    panel.message = @"Chọn nơi lưu dữ liệu gõ tắt";
    panel.nameFieldStringValue = @"LexKeyMacro.txt";
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    panel.allowedFileTypes = @[@"txt"];
#pragma clang diagnostic pop
    [panel beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse result) {
        if (result == NSModalResponseOK) {
            saveToFile(string(panel.URL.path.UTF8String));
        }
    }];
}

#pragma mark Table

- (NSInteger)numberOfRowsInTableView:(NSTableView *)tableView {
    return _shown.count;
}

- (NSView *)tableView:(NSTableView *)tableView viewForTableColumn:(NSTableColumn *)tableColumn row:(NSInteger)row {
    NSTableCellView* cell = [tableView makeViewWithIdentifier:tableColumn.identifier owner:self];
    if (!cell) {
        cell = [NSTableCellView new];
        cell.identifier = tableColumn.identifier;
        NSTextField* tf = OKLabel(@"", [NSFont systemFontOfSize:13], NSColor.labelColor);
        tf.lineBreakMode = NSLineBreakByTruncatingTail;
        [tf setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
        [cell addSubview:tf];
        cell.textField = tf;
        [NSLayoutConstraint activateConstraints:@[
            [tf.leadingAnchor constraintEqualToAnchor:cell.leadingAnchor constant:2],
            [tf.trailingAnchor constraintEqualToAnchor:cell.trailingAnchor constant:-2],
            [tf.centerYAnchor constraintEqualToAnchor:cell.centerYAnchor],
        ]];
    }
    BOOL isName = [tableColumn.identifier isEqualToString:@"name"];
    NSString* s = _shown[row][isName ? 0 : 1];
    cell.textField.stringValue = s;
    cell.textField.font = isName ? [NSFont systemFontOfSize:13 weight:NSFontWeightMedium] : [NSFont systemFontOfSize:13];
    cell.textField.toolTip = isName ? nil : s;
    return cell;
}

- (void)tableViewSelectionDidChange:(NSNotification *)notification {
    NSInteger row = _table.selectedRow;
    if (row >= 0 && row < (NSInteger)_shown.count) {
        _nameField.stringValue = _shown[row][0];
        _contentField.stringValue = _shown[row][1];
    }
    [self updateButtons];
}

#pragma mark Text fields

- (void)controlTextDidChange:(NSNotification *)notification {
    if (notification.object == _search) {
        [self applyFilter];
        return;
    }
    if (notification.object == _nameField) {
        NSString* name = _nameField.stringValue;
        if (name.length && hasMacro(string(name.UTF8String))) {
            [self selectName:name];
        } else if (_table.selectedRow >= 0) {
            //typing a new name leaves the edited row
            NSString* content = _contentField.stringValue;
            [_table deselectAll:nil];
            _nameField.stringValue = name;
            _contentField.stringValue = content;
        }
    }
    [self updateButtons];
}

@end

#pragma mark - Tab view controller

@interface OKTabViewController : NSTabViewController
@end

@implementation OKTabViewController
- (void)tabView:(NSTabView *)tabView didSelectTabViewItem:(NSTabViewItem *)tabViewItem {
    [super tabView:tabView didSelectTabViewItem:tabViewItem];
    self.view.window.title = tabViewItem.label;
}
@end

#pragma mark - Window controller

@interface OKSettingsWindowController ()
@property (nonatomic, strong) OKTabViewController* tabs;
@property (nonatomic, strong) NSMutableArray<NSView*>* panes;
@property (nonatomic, strong) OKMacroEditor* macroEditor;
@end

static OKSettingsWindowController* _shared;

@implementation OKSettingsWindowController

+ (instancetype)shared {
    if (!_shared) _shared = [[OKSettingsWindowController alloc] init];
    return _shared;
}

+ (instancetype)existing {
    return _shared;
}

- (instancetype)init {
    NSWindow* w = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, kPaneWidth, kPaneHeight)
                                              styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable
                                                backing:NSBackingStoreBuffered defer:YES];
    self = [super initWithWindow:w];
    if (!self) return nil;
    w.releasedWhenClosed = NO;
    w.toolbarStyle = NSWindowToolbarStylePreference;
    w.titlebarSeparatorStyle = NSTitlebarSeparatorStyleAutomatic;
    w.tabbingMode = NSWindowTabbingModeDisallowed;
    w.identifier = @"LexKeySettings";

    _panes = [NSMutableArray array];
    _tabs = [OKTabViewController new];
    _tabs.tabStyle = NSTabViewControllerTabStyleToolbar;
    _tabs.transitionOptions = NSViewControllerTransitionCrossfade | NSViewControllerTransitionAllowUserInteraction;
    _tabs.canPropagateSelectedChildViewControllerTitle = NO;

    [self addPane:[self typingPane] title:@"Bộ gõ" symbol:@"keyboard"];
    _macroEditor = [OKMacroEditor new];
    _macroEditor.window = w;
    [self addPane:_macroEditor.view title:@"Gõ tắt" symbol:@"text.badge.plus"];
    [self addPane:[self convertPane] title:@"Chuyển mã" symbol:@"textformat"];
    [self addPane:[self systemPane] title:@"Hệ thống" symbol:@"gearshape"];

    w.contentViewController = _tabs;
    w.title = _tabs.tabViewItems.firstObject.label;
    [w center];
    w.frameAutosaveName = @"LexKeySettingsWindow";
    return self;
}

- (void)addPane:(NSView*)view title:(NSString*)title symbol:(NSString*)symbol {
    NSViewController* vc = [NSViewController new];
    vc.view = view;
    vc.title = title;
    NSTabViewItem* item = [NSTabViewItem tabViewItemWithViewController:vc];
    item.label = title;
    item.image = OKSymbol(symbol, title);
    [_tabs addTabViewItem:item];
    [_panes addObject:view];
}

- (void)showTab:(OKSettingsTab)tab {
    [self reload];
    _tabs.selectedTabViewItemIndex = tab;
    self.window.title = _tabs.tabViewItems[tab].label;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    [NSApp activateIgnoringOtherApps:YES];
#pragma clang diagnostic pop
    [self.window makeKeyAndOrderFront:nil];
}

- (void)reload {
    for (NSView* v in _panes) OKReloadTree(v);
    [_macroEditor reloadData];
}

#pragma mark Typing

- (NSView*)typingPane {
    __weak OKSettingsWindowController* weakSelf = self;

    NSSegmentedControl* mode = [NSSegmentedControl segmentedControlWithLabels:@[@"Tiếng Việt", @"English"]
                                                                 trackingMode:NSSegmentSwitchTrackingSelectOne
                                                                       target:nil action:nil];
    mode.segmentDistribution = NSSegmentDistributionFillEqually;
    [mode.widthAnchor constraintEqualToConstant:190].active = YES;
    __weak NSSegmentedControl* weakMode = mode;
    OKOnAction(mode, ^(NSSegmentedControl* s) {
        int want = s.selectedSegment == 0 ? 1 : 0;
        if (want != vLanguage) [appDelegate onInputMethodSelected];
    });
    OKOnReload(mode, ^{ weakMode.selectedSegment = vLanguage ? 0 : 1; });

    OKShortcutField* switchKey = [OKShortcutField new];
    __weak OKShortcutField* weakSwitchKey = switchKey;
    switchKey.onChange = ^(int hotkey) {
        vSwitchKeyStatus = hotkey;
        SaveSwitchKey();
        [appDelegate refreshStatusMenu];
    };
    OKOnReload(switchKey, ^{ weakSwitchKey.hotkey = vSwitchKeyStatus; });

    NSSwitch* beep = OKBoundSwitch(^BOOL{
        return (vSwitchKeyStatus & 0x8000) != 0;
    }, ^(BOOL on) {
        vSwitchKeyStatus = on ? (vSwitchKeyStatus | 0x8000) : (vSwitchKeyStatus & ~0x8000);
        SaveSwitchKey();
    });

    NSView* modeSection = OKSection(@"Chế độ gõ", @[
        OKRow(@"Ngôn ngữ đang gõ", nil, mode),
        OKRow(@"Kiểu gõ", @"Chỉ hỗ trợ Telex. Không hỗ trợ VNI, Simple Telex hay bất kỳ kiểu gõ nào khác", ValueLabel(@"Telex")),
        OKRow(@"Bảng mã", @"Chỉ hỗ trợ Unicode dựng sẵn. Không hỗ trợ TCVN3 (ABC), VNI Windows, Unicode tổ hợp, CP1258 hay bất kỳ bảng mã nào khác", ValueLabel(@"Unicode")),
        OKRow(@"Phím tắt chuyển Việt / Anh", nil, switchKey),
        OKSubRow(@"Phát tiếng beep khi chuyển", nil, beep),
    ], @"Bấm vào ô phím tắt rồi nhấn tổ hợp mới. Có thể dùng riêng hai phím bổ trợ như ⌃⇧. Esc để huỷ, Delete để xoá phím tắt.");

    void (^spellingChanged)(BOOL) = ^(BOOL on) {
        OnSpellCheckingChanged();
        [weakSelf reload];
    };
    BOOL (^spellingOn)(void) = ^BOOL{ return [Defaults() integerForKey:@"Spelling"] != 0; };
    OKRowView* restore = OKSubRow(@"Khôi phục phím khi gõ sai", @"Từ không phải tiếng Việt được trả về đúng các phím đã gõ",
                                  OKDefaultsSwitch(@"RestoreIfInvalidWord", &vRestoreIfWrongSpelling, nil));
    OKRowView* zwjf = OKSubRow(@"Cho phép z, w, j, f làm phụ âm đầu", nil,
                               OKDefaultsSwitch(@"vAllowConsonantZFWJ", &vAllowConsonantZFWJ, nil));
    OKRowView* tempOff = OKSubRow(@"Tạm tắt kiểm tra bằng phím ⌃", @"Dùng cho từ như Đắk Lắk, Krông. Chỉ áp dụng cho từ đang gõ",
                                  OKDefaultsSwitch(@"vTempOffSpelling", &vTempOffSpelling, nil));
    for (OKRowView* r in @[restore, zwjf, tempOff]) {
        __weak OKRowView* wr = r;
        OKOnReload(r, ^{ wr.enabled = spellingOn(); });
    }
    NSView* spellSection = OKSection(@"Chính tả", @[
        OKRow(@"Kiểm tra chính tả", @"Hạn chế bỏ dấu vào những từ không phải tiếng Việt",
              OKDefaultsSwitch(@"Spelling", &vCheckSpelling, spellingChanged)),
        restore, zwjf, tempOff,
    ], nil);

    NSView* typingSection = OKSection(@"Cách gõ", @[
        OKRow(@"Đặt dấu kiểu mới (oà, uý)", @"Tắt để đặt dấu kiểu cũ: òa, úy",
              OKDefaultsSwitch(@"ModernOrthography", &vUseModernOrthography, nil)),
        OKRow(@"Bỏ dấu tự do", nil, OKDefaultsSwitch(@"FreeMark", &vFreeMark, nil)),
        OKRow(@"Viết hoa chữ cái đầu câu", @"Sau dấu chấm câu và khi xuống dòng",
              OKDefaultsSwitch(@"UpperCaseFirstChar", &vUpperCaseFirstChar, nil)),
        OKRow(@"Gõ nhanh phụ âm", @"cc→ch · gg→gi · kk→kh · nn→ng · qq→qu · pp→ph · tt→th",
              OKDefaultsSwitch(@"QuickTelex", &vQuickTelex, nil)),
        OKRow(@"Gõ tắt phụ âm đầu", @"f→ph · j→gi · w→qu, ví dụ fải → phải",
              OKDefaultsSwitch(@"vQuickStartConsonant", &vQuickStartConsonant, nil)),
        OKRow(@"Gõ tắt phụ âm cuối", @"g→ng · h→nh · k→ch, ví dụ nhah → nhanh",
              OKDefaultsSwitch(@"vQuickEndConsonant", &vQuickEndConsonant, nil)),
    ], nil);

    NSView* smartSection = OKSection(@"Tự động chuyển chế độ", @[
        OKRow(@"Nhớ chế độ gõ cho từng ứng dụng", @"Quay lại ứng dụng nào, LexKey dùng lại chế độ bạn chọn lần trước ở đó",
              OKDefaultsSwitch(@"UseSmartSwitchKey", &vUseSmartSwitchKey, nil)),
        OKRow(@"Tắt tiếng Việt khi dùng bộ gõ khác", @"Khi nguồn nhập của macOS không phải tiếng Anh, ví dụ tiếng Nhật",
              OKDefaultsSwitch(@"vOtherLanguage", &vOtherLanguage, nil)),
        OKRow(@"Tạm tắt LexKey bằng phím ⌘", @"Nhấn ⌘ để gõ nguyên văn cho tới hết từ hiện tại",
              OKDefaultsSwitch(@"vTempOffOpenKey", &vTempOffOpenKey, nil)),
    ], nil);

    return ScrollingPane(@[modeSection, spellSection, typingSection, smartSection]);
}

#pragma mark Convert

static NSInteger ConvertCaseIndex(void) {
    if (convertToolToAllCaps) return 1;
    if (convertToolToCapsFirstLetter) return 2;
    if (convertToolToCapsEachWord) return 3;
    return 0; //no option means lower case
}

static void SetConvertCase(NSInteger index) {
    convertToolToAllNonCaps = index == 0;
    convertToolToAllCaps = index == 1;
    convertToolToCapsFirstLetter = index == 2;
    convertToolToCapsEachWord = index == 3;
    NSUserDefaults* d = Defaults();
    [d setBool:convertToolToAllNonCaps forKey:@"convertToolToAllNonCaps"];
    [d setBool:convertToolToAllCaps forKey:@"convertToolToAllCaps"];
    [d setBool:convertToolToCapsFirstLetter forKey:@"convertToolToCapsFirstLetter"];
    [d setBool:convertToolToCapsEachWord forKey:@"convertToolToCapsEachWord"];
}

- (NSView*)convertPane {
    __weak OKSettingsWindowController* weakSelf = self;

    NSPopUpButton* casePopup = [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
    [casePopup addItemsWithTitles:@[@"chữ thường", @"CHỮ HOA", @"Viết hoa đầu câu", @"Viết Hoa Đầu Mỗi Từ"]];
    casePopup.translatesAutoresizingMaskIntoConstraints = NO;
    [casePopup.widthAnchor constraintGreaterThanOrEqualToConstant:190].active = YES;
    __weak NSPopUpButton* weakCase = casePopup;
    OKOnAction(casePopup, ^(NSPopUpButton* p) {
        SetConvertCase(p.indexOfSelectedItem);
        [weakSelf reload];
    });
    OKOnReload(casePopup, ^{ [weakCase selectItemAtIndex:ConvertCaseIndex()]; });

    NSSwitch* removeMark = OKBoundSwitch(^BOOL{ return convertToolRemoveMark; }, ^(BOOL on) {
        convertToolRemoveMark = on;
        [Defaults() setBool:on forKey:@"convertToolRemoveMark"];
        [weakSelf reload];
    });

    //live preview of the current options
    NSTextField* before = OKWrappingLabel(kPreviewSample, [NSFont systemFontOfSize:13], NSColor.secondaryLabelColor, 360);
    NSTextField* after = OKWrappingLabel(@"", [NSFont systemFontOfSize:13 weight:NSFontWeightMedium], NSColor.labelColor, 360);
    after.selectable = YES;
    __weak NSTextField* weakAfter = after;
    OKOnReload(after, ^{ weakAfter.stringValue = ConvertUtil(kPreviewSample) ?: @""; });

    NSView* optionsSection = OKSection(@"Tuỳ chọn chuyển đổi", @[
        OKRow(@"Kiểu chữ", nil, casePopup),
        OKRow(@"Bỏ dấu tiếng Việt", @"Tiếng Việt → Tieng Viet", removeMark),
        OKRow(@"Văn bản mẫu", nil, before),
        OKRow(@"Kết quả", nil, after),
    ], @"Công cụ đọc văn bản Unicode trong clipboard, chuyển đổi rồi ghi kết quả trở lại clipboard.");

    OKShortcutField* hotkey = [OKShortcutField new];
    __weak OKShortcutField* weakHotkey = hotkey;
    hotkey.onChange = ^(int value) {
        convertToolHotKey = value & ~0x8000;
        [Defaults() setInteger:convertToolHotKey forKey:@"convertToolHotKey"];
        [appDelegate refreshStatusMenu];
    };
    OKOnReload(hotkey, ^{ weakHotkey.hotkey = convertToolHotKey; });

    NSSwitch* notify = OKBoundSwitch(^BOOL{ return !convertToolDontAlertWhenCompleted; }, ^(BOOL on) {
        convertToolDontAlertWhenCompleted = !on;
        [Defaults() setBool:!on forKey:@"convertToolDontAlertWhenCompleted"];
    });

    NSView* quickSection = OKSection(@"Chuyển mã nhanh", @[
        OKRow(@"Phím tắt", @"Sao chép văn bản, nhấn phím tắt, rồi dán kết quả", hotkey),
        OKRow(@"Hiện thông báo khi xong", nil, notify),
    ], nil);

    //action
    NSImageView* statusIcon = [NSImageView new];
    statusIcon.translatesAutoresizingMaskIntoConstraints = NO;
    statusIcon.hidden = YES;
    NSTextField* status = OKLabel(@"", [NSFont systemFontOfSize:12], NSColor.secondaryLabelColor);
    NSButton* convert = PushButton(@"Chuyển mã clipboard", ^(id sender) {});
    convert.keyEquivalent = @"\r";
    __weak NSImageView* weakIcon = statusIcon;
    __weak NSTextField* weakStatus = status;
    OKOnAction(convert, ^(id sender) {
        BOOL ok = [OpenKeyManager quickConvert];
        NSImage* img = OKSymbol(ok ? @"checkmark.circle.fill" : @"exclamationmark.triangle.fill", nil);
        weakIcon.image = img;
        weakIcon.contentTintColor = ok ? NSColor.systemGreenColor : NSColor.systemOrangeColor;
        weakIcon.hidden = NO;
        weakStatus.stringValue = ok ? @"Đã chuyển. Kết quả nằm trong clipboard." : @"Clipboard chưa có văn bản. Hãy sao chép một đoạn văn bản trước.";
        weakStatus.textColor = NSColor.labelColor;
    });
    NSView* spacer = [NSView new];
    [spacer setContentHuggingPriority:1 forOrientation:NSLayoutConstraintOrientationHorizontal];
    NSStackView* actionRow = [NSStackView stackViewWithViews:@[statusIcon, status, spacer, convert]];
    actionRow.spacing = 6;
    actionRow.translatesAutoresizingMaskIntoConstraints = NO;
    [status setContentCompressionResistancePriority:NSLayoutPriorityDefaultLow forOrientation:NSLayoutConstraintOrientationHorizontal];
    status.lineBreakMode = NSLineBreakByTruncatingTail;

    return ScrollingPane(@[optionsSection, quickSection, actionRow]);
}

#pragma mark System

- (NSView*)systemPane {
    __weak OKSettingsWindowController* weakSelf = self;

    NSView* startSection = OKSection(@"Khởi động", @[
        OKRow(@"Mở LexKey khi đăng nhập", nil, OKDefaultsSwitch(@"RunOnStartup", NULL, ^(BOOL on) {
            [appDelegate setRunOnStartup:on];
        })),
        OKRow(@"Mở cửa sổ cài đặt khi khởi động", nil, OKDefaultsSwitch(@"ShowUIOnStartup", NULL, nil)),
        OKRow(@"Hiện biểu tượng trên Dock", nil, OKDefaultsSwitch(@"vShowIconOnDock", &vShowIconOnDock, ^(BOOL on) {
            [appDelegate showIconOnDock:on];
            [weakSelf.window makeKeyAndOrderFront:nil];
        })),
    ], nil);

    OKRowView* chromium = OKSubRow(@"Sửa lỗi trên trình duyệt Chromium (thử nghiệm)", @"Google Chrome, Brave, Microsoft Edge…",
                                   OKDefaultsSwitch(@"vFixChromiumBrowser", &vFixChromiumBrowser, nil));
    __weak OKRowView* weakChromium = chromium;
    OKOnReload(chromium, ^{ weakChromium.enabled = [Defaults() integerForKey:@"FixRecommendBrowser"] != 0; });

    NSView* compatSection = OKSection(@"Tương thích ứng dụng", @[
        OKRow(@"Sửa lỗi gợi ý từ", @"Tránh lặp chữ ở thanh địa chỉ trình duyệt, Excel và các ô có tự động hoàn thành",
              OKDefaultsSwitch(@"FixRecommendBrowser", &vFixRecommendBrowser, ^(BOOL on) { [weakSelf reload]; })),
        chromium,
        OKRow(@"Gửi từng phím", @"Chỉ bật khi một ứng dụng hiển thị sai chữ",
              OKDefaultsSwitch(@"SendKeyStepByStep", &vSendKeyStepByStep, nil)),
        OKRow(@"Tương thích bàn phím Dvorak, Colemak…", @"Thử nghiệm. Chỉ bật khi bạn không dùng bố cục QWERTY",
              OKDefaultsSwitch(@"vPerformLayoutCompat", &vPerformLayoutCompat, nil)),
    ], nil);

    NSButton* reset = PushButton(@"Khôi phục…", ^(id sender) { [weakSelf confirmReset]; });
    NSButton* quit = PushButton(@"Thoát", ^(id sender) { [NSApp terminate:nil]; });
    NSView* resetSection = OKSection(@"Khác", @[
        OKRow(@"Khôi phục cài đặt mặc định", @"Đưa mọi tuỳ chọn về mặc định. Bảng gõ tắt được giữ nguyên", reset),
        OKRow(@"Thoát LexKey", @"Ngừng bộ gõ cho đến khi bạn mở lại ứng dụng", quit),
    ], nil);

    return ScrollingPane(@[startSection, compatSection, resetSection]);
}

- (void)confirmReset {
    NSAlert* alert = [NSAlert new];
    alert.alertStyle = NSAlertStyleWarning;
    alert.messageText = @"Khôi phục cài đặt mặc định?";
    alert.informativeText = @"Mọi tuỳ chọn gõ, phím tắt và tuỳ chọn hệ thống sẽ trở về mặc định. Bảng gõ tắt không bị ảnh hưởng.";
    [alert addButtonWithTitle:@"Khôi phục"];
    [alert addButtonWithTitle:@"Huỷ"];
    alert.buttons.firstObject.hasDestructiveAction = YES;
    [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse code) {
        if (code != NSAlertFirstButtonReturn) return;
        [appDelegate loadDefaultConfig];
        [Defaults() setInteger:0 forKey:@"ShowUIOnStartup"];
        [Defaults() setInteger:1 forKey:@"RunOnStartup"];
        [appDelegate setRunOnStartup:YES];
        [self reload];
    }];
}

#pragma mark - Debug snapshots

#ifdef DEBUG
+ (void)writeSnapshotsToDirectory:(NSString*)dir {
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    NSArray* names = @[@"typing", @"macro", @"convert", @"system"];
    for (NSAppearanceName appearanceName in @[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]) {
        NSString* suffix = [appearanceName isEqualToString:NSAppearanceNameAqua] ? @"light" : @"dark";
        OKSettingsWindowController* wc = [[OKSettingsWindowController alloc] init];
        NSWindow* w = wc.window;
        w.appearance = [NSAppearance appearanceNamed:appearanceName];
        [w orderFrontRegardless];
        for (NSUInteger i = 0; i < names.count; i++) {
            wc.tabs.selectedTabViewItemIndex = i;
            w.title = wc.tabs.tabViewItems[i].label;
            [wc reload];
            [w layoutIfNeeded];
            [w displayIfNeeded];
            [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.6]];
            NSView* frameView = w.contentView.superview;
            NSBitmapImageRep* rep = [frameView bitmapImageRepForCachingDisplayInRect:frameView.bounds];
            [frameView cacheDisplayInRect:frameView.bounds toBitmapImageRep:rep];
            NSData* png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
            [png writeToFile:[dir stringByAppendingPathComponent:[NSString stringWithFormat:@"%@-%@.png", names[i], suffix]] atomically:YES];
        }
        [w close];
    }
    //menu bar icons
    for (NSAppearanceName appearanceName in @[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]) {
        NSString* suffix = [appearanceName isEqualToString:NSAppearanceNameAqua] ? @"light" : @"dark";
        NSBitmapImageRep* rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:120 pixelsHigh:44 bitsPerSample:8 samplesPerPixel:4
                                                                          hasAlpha:YES isPlanar:NO colorSpaceName:NSCalibratedRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
        rep.size = NSMakeSize(60, 22);
        [NSGraphicsContext saveGraphicsState];
        NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
        BOOL dark = [suffix isEqualToString:@"dark"];
        [(dark ? [NSColor colorWithWhite:0.15 alpha:1] : [NSColor colorWithWhite:0.93 alpha:1]) setFill];
        NSRectFill(NSMakeRect(0, 0, 60, 22));
        NSColor* tint = dark ? NSColor.whiteColor : NSColor.blackColor;
        for (int i = 0; i < 2; i++) {
            NSImage* img = OKMenuBarIcon(i == 0);
            NSImage* tinted = [NSImage imageWithSize:img.size flipped:NO drawingHandler:^BOOL(NSRect r) {
                [img drawInRect:r];
                [tint set];
                NSRectFillUsingOperation(r, NSCompositingOperationSourceAtop);
                return YES;
            }];
            [tinted drawInRect:NSMakeRect(8 + i * 26, 2, 18, 18)];
        }
        [NSGraphicsContext restoreGraphicsState];
        NSData* png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        [png writeToFile:[dir stringByAppendingPathComponent:[NSString stringWithFormat:@"menubar-%@.png", suffix]] atomically:YES];
    }
}
#endif

@end
