//
//  main.m
//  LexKey
//
//  Created by Tuyen on 1/18/19.
//  Copyright © 2019 Tuyen Mai. All rights reserved.
//

#import <Cocoa/Cocoa.h>

//LexKey used to be OpenKey (bundle id com.tuyenmai.openkey): on the first launch under the
//new bundle id, carry the old settings and macro table over so nothing has to be set up again
static void MigrateOpenKeySettings(void) {
    NSUserDefaults* defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults boolForKey:@"MigratedFromOpenKey"] || [defaults objectForKey:@"NonFirstTime"] != nil) return;
    CFStringRef oldDomain = CFSTR("com.tuyenmai.openkey");
    CFArrayRef keys = CFPreferencesCopyKeyList(oldDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
    if (keys) {
        CFDictionaryRef values = CFPreferencesCopyMultiple(keys, oldDomain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost);
        if (values) {
            [(__bridge NSDictionary*)values enumerateKeysAndObjectsUsingBlock:^(NSString* key, id value, BOOL* stop) {
                //window frames and other AppKit state belong to the old app
                if ([key hasPrefix:@"NS"]) return;
                [defaults setObject:value forKey:key];
            }];
            CFRelease(values);
        }
        CFRelease(keys);
    }
    [defaults setBool:YES forKey:@"MigratedFromOpenKey"];
}

int main(int argc, const char * argv[]) {
    @autoreleasepool {
        MigrateOpenKeySettings();
    }
    return NSApplicationMain(argc, argv);
}
