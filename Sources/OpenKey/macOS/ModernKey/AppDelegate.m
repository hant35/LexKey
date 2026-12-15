//
//  AppDelegate.m
//  ModernKey
//
//  Created by Tuyen on 1/18/19.
//  Copyright © 2019 Tuyen Mai. All rights reserved.
//

#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>
#import <Cocoa/Cocoa.h>
#import <ServiceManagement/ServiceManagement.h>
#include <libproc.h>
#include <sys/proc_info.h>
#import "AppDelegate.h"
#import "OpenKeyManager.h"
#import "MJAccessibilityUtils.h"
#import "OKSettingsWindowController.h"
#import "OKUI.h"

AppDelegate* appDelegate;
extern void OnInputMethodChanged(void);
extern void RequestNewSession(void);
extern void OnActiveAppChanged(void);

//see document in Engine.h
int vLanguage = 1;
int vFreeMark = 0;
int vCheckSpelling = 1;
int vUseModernOrthography = 1;
int vQuickTelex = 0;
#define DEFAULT_SWITCH_STATUS 0x7A000206 //default option + z
int vSwitchKeyStatus = DEFAULT_SWITCH_STATUS;
int vRestoreIfWrongSpelling = 0;
int vFixRecommendBrowser = 1;
int vUseMacro = 1;
int vUseMacroInEnglishMode = 1;
int vAutoCapsMacro = 0;
int vSendKeyStepByStep = 0;
int vUseSmartSwitchKey = 1;
int vUpperCaseFirstChar = 0;
int vTempOffSpelling = 0;
int vAllowConsonantZFWJ = 0;
int vQuickStartConsonant = 0;
int vQuickEndConsonant = 0;
int vOtherLanguage = 1; //new on version 2.0
int vTempOffOpenKey = 0; //new on version 2.0

int vShowIconOnDock = 0; //new on version 2.0

int vPerformLayoutCompat = 0;

//beta feature
int vFixChromiumBrowser = 0; //new on version 2.0

extern int convertToolHotKey;
extern bool convertToolDontAlertWhenCompleted;

@interface AppDelegate () <NSMenuDelegate>

@end


@implementation AppDelegate {
    NSStatusItem *statusItem;
    NSMenu *theMenu;
    
    NSMenuItem* menuInputMethod;
    
    NSMenuItem* mnuQuickConvert;
    NSMenuItem* mnuStatus;
    NSMenuItem* mnuSecureInput;
    NSMenuItem* mnuSecureInputSeparator;
    NSTimer* healthTimer;
    pid_t secureInputPID;
}

-(void)askPermission {
    NSAlert *alert = [[NSAlert alloc] init];
    [alert setMessageText: [NSString stringWithFormat:@"LexKey cần bạn cấp quyền để có thể hoạt động!"]];
    [alert setInformativeText:@"Vui lòng chạy lại ứng dụng sau khi cấp quyền."];

    [alert addButtonWithTitle:@"Không"];
    [alert addButtonWithTitle:@"Cấp quyền"];

    //OpenKey runs as a menu bar (accessory) app, so it must activate itself or the alert stays hidden behind other windows
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    [NSApp activateIgnoringOtherApps:YES];
#pragma clang diagnostic pop
    [alert.window makeKeyAndOrderFront:nil];
    [alert.window setLevel:NSStatusWindowLevel];

    NSModalResponse res = [alert runModal];

    if (res == 1001) {
        MJAccessibilityOpenPanel();
    }

    [NSApp terminate:0];
}

//macOS only delivers key events to the event tap when Input Monitoring is allowed;
//without it the tap gets mouse events only and typing silently stays unaccented
-(void)askInputMonitoringPermission {
    //adds OpenKey to the Input Monitoring list (and shows the system prompt the first time)
    CGRequestListenEventAccess();

    NSAlert *alert = [[NSAlert alloc] init];
    [alert setMessageText:@"LexKey cần quyền Theo dõi đầu vào (Input Monitoring)"];
    [alert setInformativeText:@"Không có quyền này, LexKey không đọc được phím bạn gõ nên không thể thêm dấu tiếng Việt.\n\nVào Cài đặt hệ thống → Quyền riêng tư & Bảo mật → Theo dõi đầu vào, bật LexKey, rồi mở lại ứng dụng."];
    [alert addButtonWithTitle:@"Mở Cài đặt"];
    [alert addButtonWithTitle:@"Thoát"];

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    [NSApp activateIgnoringOtherApps:YES];
#pragma clang diagnostic pop
    [alert.window setLevel:NSStatusWindowLevel];

    if ([alert runModal] == NSAlertFirstButtonReturn) {
        [[NSWorkspace sharedWorkspace] openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"]];
    }
    [NSApp terminate:0];
}

- (void)applicationDidFinishLaunching:(NSNotification *)aNotification {
    appDelegate = self;

#ifdef DEBUG
    //render the settings UI to PNG files and quit: OpenKey -OKSnapshotDir /path/to/dir
    NSString* snapshotDir = [[NSUserDefaults standardUserDefaults] stringForKey:@"OKSnapshotDir"];
    if (snapshotDir.length) {
        [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
        [OKSettingsWindowController writeSnapshotsToDirectory:snapshotDir];
        exit(0);
    }
#endif
    
    [self registerSupportedNotification];
    
    //set quick tooltip
    [[NSUserDefaults standardUserDefaults] setObject: [NSNumber numberWithInt: 50]
                                              forKey: @"NSInitialToolTipDelay"];
    
    //check whether this app has been launched before that or not
    //Only check instances owned by current user (for multi-user/Fast User Switching support)
    uid_t currentUID = getuid();
    NSArray<NSRunningApplication *>* runningApps = [[NSWorkspace sharedWorkspace] runningApplications];
    pid_t myPID = [[NSProcessInfo processInfo] processIdentifier];
    BOOL alreadyRunning = NO;

    for (NSRunningApplication *app in runningApps) {
        if ([app.bundleIdentifier isEqualToString:OPENKEY_BUNDLE] &&
            app.processIdentifier != myPID) {
            pid_t pid = app.processIdentifier;
            struct proc_bsdinfo proc;
            int size = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &proc, sizeof(proc));
            if (size == sizeof(proc) && proc.pbi_uid == currentUID) {
                alreadyRunning = YES;
                break;
            }
        }
    }

    if (alreadyRunning) {
        [NSApp terminate:nil];
        return;
    }
    
    // check if user granted Accessabilty permission
    if (!MJAccessibilityIsEnabled()) {
        [self askPermission];
        return;
    }
    if (!CGPreflightListenEventAccess()) {
        [self askInputMonitoringPermission];
        return;
    }
    
    vShowIconOnDock = (int)[[NSUserDefaults standardUserDefaults] integerForKey:@"vShowIconOnDock"];
    if (vShowIconOnDock)
        [NSApp setActivationPolicy: NSApplicationActivationPolicyRegular];
    
    if (vSwitchKeyStatus & 0x8000)
        NSBeep();

    [self createStatusBarMenu];
    
    //init
    dispatch_async(dispatch_get_main_queue(), ^{
        if (![OpenKeyManager initEventTap]) {
            [self onControlPanelSelected];
        } else {
            NSInteger showui = [[NSUserDefaults standardUserDefaults] integerForKey:@"ShowUIOnStartup"];
            if (showui == 1) {
                [self onControlPanelSelected];
            }
        }
        [self setQuickConvertString];
    });
    
    //load default config if is first launch
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"NonFirstTime"] == 0) {
        [self loadDefaultConfig];
    }
    [[NSUserDefaults standardUserDefaults] setInteger:1 forKey:@"NonFirstTime"];
    
    //correct run on startup
    NSInteger val = [[NSUserDefaults standardUserDefaults] integerForKey:@"RunOnStartup"];
    [appDelegate setRunOnStartup:val];
}

- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)flag {
    [self onControlPanelSelected];
    return YES;
}

- (void)applicationWillTerminate:(NSNotification *)aNotification {
    // Insert code here to tear down your application
}

static NSMenuItem* AddMenuItem(NSMenu* menu, NSString* title, SEL action, NSString* key, NSString* symbol) {
    NSMenuItem* item = [menu addItemWithTitle:title action:action keyEquivalent:key ?: @""];
    if (symbol) item.image = OKSymbol(symbol, nil);
    return item;
}

-(void) createStatusBarMenu {
    NSStatusBar *statusBar = [NSStatusBar systemStatusBar];
    statusItem = [statusBar statusItemWithLength:NSVariableStatusItemLength];
    statusItem.button.image = OKMenuBarIcon(YES);
    statusItem.button.toolTip = @"LexKey";

    theMenu = [[NSMenu alloc] initWithTitle:@""];
    [theMenu setAutoenablesItems:NO];

    //shown only while another app holds Secure Input and keeps every keyboard tool from reading keys
    mnuSecureInput = AddMenuItem(theMenu, @"", @selector(onSecureInputSelected), nil, @"exclamationmark.triangle.fill");
    mnuSecureInput.hidden = YES;
    mnuSecureInputSeparator = [NSMenuItem separatorItem];
    mnuSecureInputSeparator.hidden = YES;
    [theMenu addItem:mnuSecureInputSeparator];

    //read-only status line
    mnuStatus = [theMenu addItemWithTitle:@"" action:nil keyEquivalent:@""];
    mnuStatus.enabled = NO;

    menuInputMethod = AddMenuItem(theMenu, @"Gõ tiếng Việt", @selector(onInputMethodSelected), nil, nil);
    [theMenu addItem:[NSMenuItem separatorItem]];

    mnuQuickConvert = AddMenuItem(theMenu, @"Chuyển mã nhanh", @selector(onQuickConvert), nil, @"wand.and.stars");
    AddMenuItem(theMenu, @"Công cụ chuyển mã…", @selector(onConvertTool), nil, @"textformat");
    AddMenuItem(theMenu, @"Bảng gõ tắt…", @selector(onMacroSelected), nil, @"text.badge.plus");
    [theMenu addItem:[NSMenuItem separatorItem]];

    AddMenuItem(theMenu, @"Cài đặt…", @selector(onControlPanelSelected), @",", @"gearshape");
    [theMenu addItem:[NSMenuItem separatorItem]];

    AddMenuItem(theMenu, @"Thoát LexKey", @selector(terminate:), @"q", nil);

    theMenu.delegate = self;
    [statusItem setMenu:theMenu];

    [self fillData];
    [self startHealthCheck];
}

#pragma mark -Typing health

//macOS can switch the event tap off at any time, and any app can hold Secure Input;
//check both regularly so typing recovers by itself and the user can see why it stopped
-(void)startHealthCheck {
    healthTimer = [NSTimer scheduledTimerWithTimeInterval:2.0 target:self selector:@selector(checkTypingHealth) userInfo:nil repeats:YES];
    healthTimer.tolerance = 1.0;
    [[NSRunLoop currentRunLoop] addTimer:healthTimer forMode:NSRunLoopCommonModes];
}

-(void)checkTypingHealth {
    if ([OpenKeyManager ensureEventTapAlive]) {
        RequestNewSession();
    }
    [self updateSecureInputStatus];
}

-(NSString*)nameOfProcess:(pid_t)pid {
    NSRunningApplication* app = [NSRunningApplication runningApplicationWithProcessIdentifier:pid];
    if (app.localizedName.length)
        return app.localizedName;
    char name[PROC_PIDPATHINFO_MAXSIZE] = {0};
    if (proc_name(pid, name, sizeof(name)) > 0)
        return [NSString stringWithUTF8String:name];
    return [NSString stringWithFormat:@"PID %d", pid];
}

-(void)updateSecureInputStatus {
    pid_t pid = [OpenKeyManager secureInputPID];
    //our own settings window never turns Secure Input on, but ignore it to be safe
    if (pid == getpid())
        pid = 0;
    if (pid == secureInputPID)
        return;
    secureInputPID = pid;
    BOOL locked = pid != 0;
    mnuSecureInput.hidden = !locked;
    mnuSecureInputSeparator.hidden = !locked;
    statusItem.button.appearsDisabled = locked;
    if (locked) {
        NSString* name = [self nameOfProcess:pid];
        mnuSecureInput.title = [NSString stringWithFormat:@"%@ đang khoá bàn phím (Secure Input)", name];
        mnuSecureInput.toolTip = @"Khi một ứng dụng bật Secure Input (thường ở ô mật khẩu), macOS không cho bộ gõ nào đọc phím. Rời ô mật khẩu hoặc thoát ứng dụng này để gõ tiếng Việt lại.";
        statusItem.button.toolTip = [NSString stringWithFormat:@"LexKey tạm thời không gõ được: %@ đang bật Secure Input", name];
    } else {
        statusItem.button.toolTip = @"LexKey";
    }
}

-(void)onSecureInputSelected {
    if (secureInputPID == 0)
        return;
    NSString* name = [self nameOfProcess:secureInputPID];
    NSAlert* alert = [[NSAlert alloc] init];
    alert.messageText = [NSString stringWithFormat:@"%@ đang bật Secure Input", name];
    alert.informativeText = @"Trong lúc này macOS chặn mọi bộ gõ đọc phím, nên LexKey (và các bộ gõ tiếng Việt khác) không thêm dấu được.\n\nNếu bạn đang nhập mật khẩu, đây là bình thường: rời ô mật khẩu là gõ lại được. Nếu không, hãy chuyển sang ứng dụng đó và đóng ô mật khẩu đang mở, hoặc thoát hẳn ứng dụng. Không cần khởi động lại máy.";
    [alert addButtonWithTitle:@"Chuyển tới ứng dụng"];
    [alert addButtonWithTitle:@"Đóng"];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    [NSApp activateIgnoringOtherApps:YES];
#pragma clang diagnostic pop
    if ([alert runModal] == NSAlertFirstButtonReturn) {
        NSRunningApplication* app = [NSRunningApplication runningApplicationWithProcessIdentifier:secureInputPID];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        [app activateWithOptions:NSApplicationActivateIgnoringOtherApps];
#pragma clang diagnostic pop
    }
}

- (void)menuNeedsUpdate:(NSMenu *)menu {
    [self checkTypingHealth];
}

-(void)refreshStatusMenu {
    [self fillData];
    [self setQuickConvertString];
}

-(void)setQuickConvertString {
    NSString* hotKey = OKHotkeyString(convertToolHotKey);
    [mnuQuickConvert setTitle: hotKey.length ? [NSString stringWithFormat:@"Chuyển mã nhanh   %@", hotKey] : @"Chuyển mã nhanh"];
}

-(void)loadDefaultConfig {
    vLanguage = 1; [[NSUserDefaults standardUserDefaults] setInteger:vLanguage forKey:@"InputMethod"];
    vFreeMark = 0; [[NSUserDefaults standardUserDefaults] setInteger:vFreeMark forKey:@"FreeMark"];
    vCheckSpelling = 1; [[NSUserDefaults standardUserDefaults] setInteger:vCheckSpelling forKey:@"Spelling"];
    vSwitchKeyStatus = DEFAULT_SWITCH_STATUS; [[NSUserDefaults standardUserDefaults] setInteger:vSwitchKeyStatus forKey:@"SwitchKeyStatus"];
    vQuickTelex = 0; [[NSUserDefaults standardUserDefaults] setInteger:vQuickTelex forKey:@"QuickTelex"];
    vUseModernOrthography = 0; [[NSUserDefaults standardUserDefaults] setInteger:vUseModernOrthography forKey:@"ModernOrthography"];
    vRestoreIfWrongSpelling = 0; [[NSUserDefaults standardUserDefaults] setInteger:vRestoreIfWrongSpelling forKey:@"RestoreIfInvalidWord"];
    vFixRecommendBrowser = 1; [[NSUserDefaults standardUserDefaults] setInteger:vFixRecommendBrowser forKey:@"FixRecommendBrowser"];
    vUseMacro = 1; [[NSUserDefaults standardUserDefaults] setInteger:vUseMacro forKey:@"UseMacro"];
    vUseMacroInEnglishMode = 0; [[NSUserDefaults standardUserDefaults] setInteger:vUseMacroInEnglishMode forKey:@"UseMacroInEnglishMode"];
    vSendKeyStepByStep = 0;[[NSUserDefaults standardUserDefaults] setInteger:vUseMacroInEnglishMode forKey:@"SendKeyStepByStep"];
    vUseSmartSwitchKey = 1;[[NSUserDefaults standardUserDefaults] setInteger:vUseSmartSwitchKey forKey:@"UseSmartSwitchKey"];
    vUpperCaseFirstChar = 0;[[NSUserDefaults standardUserDefaults] setInteger:vUpperCaseFirstChar forKey:@"UpperCaseFirstChar"];
    vTempOffSpelling = 0;[[NSUserDefaults standardUserDefaults] setInteger:vTempOffSpelling forKey:@"vTempOffSpelling"];
    vAllowConsonantZFWJ = 0;[[NSUserDefaults standardUserDefaults] setInteger:vAllowConsonantZFWJ forKey:@"vAllowConsonantZFWJ"];
    vQuickStartConsonant = 0;[[NSUserDefaults standardUserDefaults] setInteger:vQuickStartConsonant forKey:@"vQuickStartConsonant"];
    vQuickEndConsonant = 0;[[NSUserDefaults standardUserDefaults] setInteger:vQuickEndConsonant forKey:@"vQuickEndConsonant"];
    vOtherLanguage = 1;[[NSUserDefaults standardUserDefaults] setInteger:vOtherLanguage forKey:@"vOtherLanguage"];
    vTempOffOpenKey = 0;[[NSUserDefaults standardUserDefaults] setInteger:vTempOffOpenKey forKey:@"vTempOffOpenKey"];
    vShowIconOnDock = 0;[[NSUserDefaults standardUserDefaults] setInteger:vShowIconOnDock forKey:@"vShowIconOnDock"];
    vFixChromiumBrowser = 0;[[NSUserDefaults standardUserDefaults] setInteger:vFixChromiumBrowser forKey:@"vFixChromiumBrowser"];
    vPerformLayoutCompat = 0;[[NSUserDefaults standardUserDefaults] setInteger:vPerformLayoutCompat forKey:@"vPerformLayoutCompat"];

    [[NSUserDefaults standardUserDefaults] setInteger:1 forKey:@"GrayIcon"];
    [[NSUserDefaults standardUserDefaults] setInteger:1 forKey:@"RunOnStartup"];

    [self fillData];
    [[OKSettingsWindowController existing] reload];
}

-(void)setRunOnStartup:(BOOL)val {
    CFStringRef appId = (__bridge CFStringRef)@"vn.hana.lexkey.helper";
    SMLoginItemSetEnabled(appId, val);
}

-(void)setGrayIcon:(BOOL)val {
    [self fillData];
}

-(void)showIconOnDock:(BOOL)val {
    [NSApp setActivationPolicy: val ? NSApplicationActivationPolicyRegular : NSApplicationActivationPolicyAccessory];
}

#pragma mark -StatusBar menu data

- (void) fillData {
    //fill data
    NSInteger intInputMethod = [[NSUserDefaults standardUserDefaults] integerForKey:@"InputMethod"];
    //menu bar icon is always a template image, so it follows the menu bar's light/dark appearance
    statusItem.button.image = OKMenuBarIcon(intInputMethod == 1);
    [menuInputMethod setState:intInputMethod == 1 ? NSControlStateValueOn : NSControlStateValueOff];
    vLanguage = (int)intInputMethod;
    
    NSInteger intSwitchKeyStatus = [[NSUserDefaults standardUserDefaults] integerForKey:@"SwitchKeyStatus"];
    vSwitchKeyStatus = (int)intSwitchKeyStatus;
    if (vSwitchKeyStatus == 0)
        vSwitchKeyStatus = DEFAULT_SWITCH_STATUS;

    mnuStatus.title = intInputMethod == 1 ? @"Đang gõ: Tiếng Việt (Telex)" : @"Đang gõ: English";
    NSString* switchKey = OKHotkeyString(vSwitchKeyStatus);
    menuInputMethod.title = switchKey.length ? [NSString stringWithFormat:@"Gõ tiếng Việt   %@", switchKey] : @"Gõ tiếng Việt";
    
    //
    NSInteger intRunOnStartup = [[NSUserDefaults standardUserDefaults] integerForKey:@"RunOnStartup"];
    [self setRunOnStartup:intRunOnStartup ? YES : NO];

}

-(void)onImputMethodChanged:(BOOL)willNotify {
    NSInteger intInputMethod = [[NSUserDefaults standardUserDefaults] integerForKey:@"InputMethod"];
    if (intInputMethod == 0)
        intInputMethod = 1;
    else
        intInputMethod = 0;
    vLanguage = (int)intInputMethod;
    [[NSUserDefaults standardUserDefaults] setInteger:intInputMethod forKey:@"InputMethod"];

    [self fillData];
    [[OKSettingsWindowController existing] reload];

    if (willNotify)
        OnInputMethodChanged();
}

#pragma mark -StatusBar menu action
- (void)onInputMethodSelected {
    [self onImputMethodChanged:YES];
}

-(void)onQuickConvert {
    if ([OpenKeyManager quickConvert]) {
        if (!convertToolDontAlertWhenCompleted) {
            [OpenKeyManager showMessage: nil message:@"Chuyển mã thành công!" subMsg:@"Kết quả đã được lưu trong clipboard."];
        }
    } else {
        [OpenKeyManager showMessage: nil message:@"Không có dữ liệu trong clipboard!" subMsg:@"Hãy sao chép một đoạn text để chuyển đổi!"];
    }
}

-(void)onConvertTool {
    [[OKSettingsWindowController shared] showTab:OKSettingsTabConvert];
}

-(void) onControlPanelSelected {
    [[OKSettingsWindowController shared] showTab:OKSettingsTabTyping];
}

-(void) onMacroSelected {
    [[OKSettingsWindowController shared] showTab:OKSettingsTabMacro];
}

#pragma mark -Short key event
-(void)onSwitchLanguage {
    [self onInputMethodSelected];
}

#pragma mark Reset OpenKey after mac computer awake
-(void)receiveWakeNote: (NSNotification*)note {
    [OpenKeyManager initEventTap];
}

-(void)receiveSleepNote: (NSNotification*)note {
    [OpenKeyManager stopEventTap];
}

-(void)receiveActiveSpaceChanged: (NSNotification*)note {
    RequestNewSession();
}

-(void)activeAppChanged: (NSNotification*)note {
    if (vUseSmartSwitchKey && [OpenKeyManager isInited]) {
        OnActiveAppChanged();
    }
}

-(void)registerSupportedNotification {
    [[[NSWorkspace sharedWorkspace] notificationCenter] addObserver: self
                                                           selector: @selector(receiveWakeNote:)
                                                               name: NSWorkspaceDidWakeNotification object: NULL];
    
    [[[NSWorkspace sharedWorkspace] notificationCenter] addObserver: self
                                                           selector: @selector(receiveSleepNote:)
                                                               name: NSWorkspaceWillSleepNotification object: NULL];
    
    [[[NSWorkspace sharedWorkspace] notificationCenter] addObserver: self
                                                           selector: @selector(receiveActiveSpaceChanged:)
                                                               name: NSWorkspaceActiveSpaceDidChangeNotification object: NULL];
    
    [[[NSWorkspace sharedWorkspace] notificationCenter] addObserver: self
                                                           selector: @selector(activeAppChanged:)
                                                               name: NSWorkspaceDidActivateApplicationNotification object: NULL];
}
@end
