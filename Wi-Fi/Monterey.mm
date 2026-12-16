// SPDX-License-Identifier: GPL-3.0-only
// 2026-12-16. AppKit front end for Ath10k Connectivity's in-process driver.
#import <Cocoa/Cocoa.h>
#import "Driver/AthDriver.h"
#include <ifaddrs.h>
#include <arpa/inet.h>
#include <netinet/in.h>

// A Wi-Fi association can precede DHCP. Only inspect this driver's interface.
static bool hasIPv4(NSString *name) {
    struct ifaddrs *list = nullptr;
    if (!name.length || getifaddrs(&list) != 0) return false;
    bool found = false;
    for (auto *it = list; it; it = it->ifa_next) {
        if (!it->ifa_addr || it->ifa_addr->sa_family != AF_INET ||
            strcmp(it->ifa_name, name.UTF8String)) continue;
        uint32_t ip = ntohl(reinterpret_cast<sockaddr_in *>(it->ifa_addr)->sin_addr.s_addr);
        if (ip && (ip >> 16) != 0xa9fe && (ip >> 24) != 127) { found = true; break; }
    }
    freeifaddrs(list);
    return found;
}

static NSTextField *label(NSView *view, NSString *s, NSRect frame, CGFloat size, BOOL bold) {
    NSTextField *l = [NSTextField wrappingLabelWithString:s];
    l.font = [NSFont systemFontOfSize:size weight:bold ? NSFontWeightSemibold : NSFontWeightRegular];
    l.frame = frame;
    l.selectable = YES;
    l.textColor = bold ? NSColor.labelColor : NSColor.secondaryLabelColor;
    [view addSubview:l];
    return l;
}
static NSButton *button(NSView *view, NSString *title, NSRect frame, id owner, SEL action) {
    NSButton *b = [NSButton buttonWithTitle:title target:owner action:action];
    b.frame = frame;
    [view addSubview:b];
    return b;
}
static NSString *displayName(NSString *name) {
    NSMutableCharacterSet *set = [NSCharacterSet.controlCharacterSet mutableCopy];
    [set addCharactersInRange:NSMakeRange(0x2028,7)];
    [set addCharactersInRange:NSMakeRange(0x2066,4)];
    return [[name componentsSeparatedByCharactersInSet:set] componentsJoinedByString:@" "];
}

@interface Monterey : NSObject <NSApplicationDelegate> {
    NSWindow *_window;
    AthDriver *_d;
    NSTimer *_timer;
    NSPopUpButton *_picker;
    NSSecureTextField *_secret;
    NSTextField *_hidden, *_headline, *_state, *_radio, *_details;
    NSButton *_join, *_leave, *_scan;
    NSArray *_shown;
    id<NSObject> _activity;
}
@end
@implementation Monterey
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    (void)note;
    _d = [AthDriver new];
    _d.autoRecover = NO;
    _window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,620,436)
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable
        backing:NSBackingStoreBuffered defer:NO];
    _window.releasedWhenClosed = NO;
    _window.title = @"QCA9377 Wi-Fi";
    NSView *v = _window.contentView;
    NSImageView *icon = [[NSImageView alloc] initWithFrame:NSMakeRect(24,370,38,38)];
    icon.image = [[NSImage imageWithSystemSymbolName:@"wifi" accessibilityDescription:@"Wi-Fi"]
                  imageWithSymbolConfiguration:[NSImageSymbolConfiguration configurationWithPointSize:26 weight:NSFontWeightMedium]];
    icon.contentTintColor = NSColor.controlAccentColor;
    [v addSubview:icon];
    _headline = label(v,@"Waiting for driver",NSMakeRect(74,383,520,30),21,YES);
    _radio = label(v,@"",NSMakeRect(75,358,518,23),12,NO);
    label(v,@"Network",NSMakeRect(26,320,460,22),13,YES);
    _picker = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(22,285,454,32) pullsDown:NO];
    _picker.target = self; _picker.action = @selector(picked:);
    [v addSubview:_picker];
    _scan = button(v,@"Scan",NSMakeRect(477,285,122,32),self,@selector(scan:));
    _details = label(v,@"",NSMakeRect(26,251,568,32),12,NO);
    _secret = [[NSSecureTextField alloc] initWithFrame:NSMakeRect(26,212,341,27)];
    _secret.placeholderString = @"WPA2 password";
    [_secret setAccessibilityLabel:@"WPA2 password"];
    [v addSubview:_secret];
    _hidden = [[NSTextField alloc] initWithFrame:NSMakeRect(377,212,217,27)];
    _hidden.placeholderString = @"Hidden network name";
    [_hidden setAccessibilityLabel:@"Hidden network name"];
    [v addSubview:_hidden];
    _join = button(v,@"Connect",NSMakeRect(477,160,122,34),self,@selector(join:));
    _join.keyEquivalent = @"\r";
    _leave = button(v,@"Disconnect",NSMakeRect(348,160,128,34),self,@selector(leave:));
    button(v,@"Diagnostics",NSMakeRect(20,160,128,34),self,@selector(info:));
    NSBox *rule = [[NSBox alloc] initWithFrame:NSMakeRect(26,144,568,1)];
    rule.boxType = NSBoxSeparator;
    [v addSubview:rule];
    _state = label(v,@"",NSMakeRect(26,67,568,65),13,YES);
    label(v,@"Keep this app open for WPA2 key updates. Minimize it with ⌘M.\nPasswords are not saved. Quit to end the session.", NSMakeRect(26,13,568,43),12,NO);
    NSNotificationCenter *nc = NSWorkspace.sharedWorkspace.notificationCenter;
    [nc addObserver:self selector:@selector(sleep:) name:NSWorkspaceWillSleepNotification object:nil];
    [nc addObserver:self selector:@selector(wake:) name:NSWorkspaceDidWakeNotification object:nil];
    [_d start];
    [self update:nil];
    _timer = [NSTimer scheduledTimerWithTimeInterval:0.5 target:self selector:@selector(update:) userInfo:nil repeats:YES];
    [_window center]; [_window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
}
- (void)update:(id)sender {
    (void)sender;
    if (_shown != _d.networks) {
        _shown = _d.networks;
        [_picker removeAllItems];
        for (NSDictionary *row in _shown) {
            NSString *name = displayName(row[@"ssid"]);
            NSString *title = [NSString stringWithFormat:@"%@   ·   Ch %@   ·   %@",name,row[@"channel"],row[@"bssid"]];
            [_picker addItemWithTitle:title];
        }
        if (!_shown.count) [_picker addItemWithTitle:@"No networks yet"];
        else if (_d.selectedIndex >= 0 && _d.selectedIndex < (NSInteger)_shown.count)
            [_picker selectItemAtIndex:_d.selectedIndex];
        _secret.stringValue = @""; _hidden.stringValue = @"";
    }
    NSInteger i = _picker.indexOfSelectedItem;
    NSDictionary *row = (i >= 0 && i < (NSInteger)_shown.count) ? _shown[i] : nil;
    BOOL editable = _d.available && _d.editingEnabled && !_d.scanning;
    BOOL secure = [row[@"secure"] boolValue] && [row[@"supported"] boolValue];
    BOOL hidden = [row[@"hidden"] boolValue];
    _picker.enabled = editable && row != nil;
    _secret.enabled = editable && secure;
    _hidden.hidden = !hidden;
    _hidden.enabled = editable && hidden && _d.hiddenSSIDAvailable;
    _scan.title = _d.scanning ? @"Stop scan" : @"Scan";
    _scan.enabled = _d.available && _d.extensionsAvailable && !_d.sessionActive;
    _join.enabled = editable && _d.canConnect && secure && (!hidden || _d.hiddenSSIDAvailable);
    _leave.enabled = _d.canDisconnect || _d.canCancel;
    _leave.title = _d.canDisconnect ? @"Disconnect" : @"Cancel";
    BOOL addressed = _d.linkUp && hasIPv4(_d.interfaceName);
    _headline.stringValue = _d.linkUp ? (addressed ? @"Connected" : @"Associated") : (_d.available ? (_d.scanning ? @"Scanning…" : @"QCA9377 Wi-Fi") : @"Waiting for driver");
    _radio.stringValue = [NSString stringWithFormat:@"Ath10kMac %@   ·   %@   ·   Monterey 12",_d.driverVersion.length ? _d.driverVersion : @"",_d.interfaceName.length ? _d.interfaceName : @"No Ethernet interface yet"];
    NSString *signal = [row[@"signal"] integerValue] == INT32_MIN ? @"Signal unavailable" :
        [NSString stringWithFormat:@"~%@ dBm",row[@"signal"]];
    _details.stringValue = row ? [NSString stringWithFormat:@"%@   ·   %@   ·   %@",row[@"security"],signal,secure ? @"WPA2-Personal / AES" : @"Use a supported WPA2-Personal network"] : @"The first passive scan can take a minute.";
    _state.stringValue = (_d.linkUp && _d.canDisconnect) ?
        [NSString stringWithFormat:@"%@  ·  %@", displayName(_d.connectedSSID),
         addressed ? @"IPv4 address assigned. Test browsing to confirm internet access." :
         @"Waiting for IPv4. Check the Ethernet service and DHCP in Network preferences."] :
        (_d.status ?: @"");
    if (_d.sessionActive && !_activity)
        _activity = [NSProcessInfo.processInfo beginActivityWithOptions:NSActivityUserInitiatedAllowingIdleSystemSleep reason:@"Service Wi-Fi key updates"];
    if (!_d.sessionActive && _activity) {
        [NSProcessInfo.processInfo endActivity:_activity]; _activity = nil;
    }
}
- (void)picked:(id)sender {
    (void)sender;
    _d.selectedIndex = _picker.indexOfSelectedItem;
    _secret.stringValue = @""; _hidden.stringValue = @"";
    [self update:nil];
}
- (void)join:(id)sender {
    (void)sender;
    if (!_join.enabled || _shown != _d.networks || !_d.canConnect) return;
    _d.selectedIndex = _picker.indexOfSelectedItem;
    _d.hiddenSSID = _hidden.stringValue;
    _d.password = _secret.stringValue;
    _secret.stringValue = @"";
    [_d connect];
    _d.password = @"";
    [self update:nil];
}
- (void)leave:(id)sender { (void)sender; [_d disconnect]; [self update:nil]; }
- (void)scan:(id)sender { (void)sender; [_d refresh]; [self update:nil]; }
- (void)sleep:(NSNotification *)n { (void)n; _secret.stringValue = @""; [_d suspend]; }
- (void)wake:(NSNotification *)n { (void)n; [_d resume]; [self update:nil]; }
- (void)info:(id)sender {
    (void)sender;
    NSAlert *alert = [NSAlert new];
    alert.messageText = @"Driver diagnostics";
    alert.informativeText = _d.available ? _d.diagnostics : @"Check the USB EFI entry and verify that the card is PCI 168c:0042. Run the read-only check from the package for more detail.";
    [alert beginSheetModalForWindow:_window completionHandler:nil];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender { (void)sender; return YES; }
- (void)applicationWillTerminate:(NSNotification *)note {
    (void)note;
    [_timer invalidate]; _secret.stringValue = @"";
    [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:self];
    [_d shutdown];
    if (_activity) [NSProcessInfo.processInfo endActivity:_activity];
}
@end

int main(void) {
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyRegular];
        NSMenu *bar = [NSMenu new];
        NSMenu *main = [NSMenu new];
        [main addItemWithTitle:@"Minimize" action:@selector(performMiniaturize:) keyEquivalent:@"m"];
        [main addItemWithTitle:@"Quit QCA9377 Wi-Fi" action:@selector(terminate:) keyEquivalent:@"q"];
        [bar addItemWithTitle:@"" action:nil keyEquivalent:@""].submenu = main;
        NSMenu *edit = [[NSMenu alloc] initWithTitle:@"Edit"];
        [edit addItemWithTitle:@"Paste" action:@selector(paste:) keyEquivalent:@"v"];
        [edit addItemWithTitle:@"Select All" action:@selector(selectAll:) keyEquivalent:@"a"];
        [bar addItemWithTitle:@"Edit" action:nil keyEquivalent:@""].submenu = edit;
        app.mainMenu = bar;
        __attribute__((objc_precise_lifetime)) Monterey *controller = [Monterey new];
        app.delegate = controller;
        [app run];
    }
    return 0;
}
