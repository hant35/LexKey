//
//  AppDelegate.h
//  ModernKey
//
//  Created by Tuyen on 1/18/19.
//  Copyright © 2019 Tuyen Mai. All rights reserved.
//

#import <Cocoa/Cocoa.h>

#define OPENKEY_BUNDLE @"vn.hana.lexkey"

@interface AppDelegate : NSObject <NSApplicationDelegate>

-(void)onImputMethodChanged:(BOOL)willNotify;
-(void)onInputMethodSelected;

-(void)askPermission;


-(void)setRunOnStartup:(BOOL)val;
-(void)loadDefaultConfig;

-(void)setGrayIcon:(BOOL)val;

-(void)onMacroSelected;
-(void)onControlPanelSelected;
-(void)onConvertTool;
-(void)onQuickConvert;
-(void)setQuickConvertString;
-(void)refreshStatusMenu;

-(void)showIconOnDock:(BOOL)val;
@end

