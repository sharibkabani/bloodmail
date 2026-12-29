// The parts of Bloodmail that only macOS can do: a WebKit view that shows mail, and the Dock menu.
// Everything here runs on the main thread. News for the app is queued as short lines of text and a
// byte on `bell` wakes it.
#import <AppKit/AppKit.h>
#import <Quartz/Quartz.h>
#import <ServiceManagement/ServiceManagement.h>
#import <UserNotifications/UserNotifications.h>
#import <WebKit/WebKit.h>
#import <objc/runtime.h>
#include <sys/socket.h>

static const char kPage[] = {
#embed "../assets/reader.html"
    , 0};

static const uint8_t kLetter[] = {
#embed "../assets/letter.png"
};

static NSMutableArray<NSString *> *g_news;
static int g_bell = -1;

static void tell(NSString *line) {
    if (g_news.count > 256) return;
    [g_news addObject:line];
    (void)send(g_bell, "!", 1, 0);
}

static NSView *app_view(NSWindow *w) {
    for (NSView *v in w.contentView.subviews) if ([NSStringFromClass(v.class) isEqualToString:@"UiMetalView"]) return v;
    return nil;
}

static void come_forward(void) {
    [NSApp unhide:nil];
    for (NSWindow *w in NSApp.windows) if (app_view(w)) { if (w.isMiniaturized) [w deminiaturize:nil]; [w makeKeyAndOrderFront:nil]; }
    [NSApp activateIgnoringOtherApps:YES];
}

// ---- the reader

static BOOL g_typing; // a field in the page has the keyboard

@interface WKWebView (Editing) // Declared nowhere, but every Mac web view answers to these.
- (void)paste:(id)sender;
- (void)pasteAsPlainText:(id)sender;
@end
@interface BloodmailReader : WKWebView
@end
@implementation BloodmailReader
// Clicking in a message must not take the app's shortcuts away. Keys that read or copy stay here;
// the rest go back to the app.
- (BOOL)hands_back:(NSEvent *)e {
    NSEventModifierFlags held = e.modifierFlags & (NSEventModifierFlagCommand | NSEventModifierFlagControl | NSEventModifierFlagOption);
    unichar c = e.charactersIgnoringModifiers.length ? [e.charactersIgnoringModifiers characterAtIndex:0] : 0;
    BOOL reading = held == NSEventModifierFlagCommand ? (c == 'c' || c == 'a')
        : (c == ' ' || c == NSUpArrowFunctionKey || c == NSDownArrowFunctionKey || c == NSPageUpFunctionKey || c == NSPageDownFunctionKey || c == NSHomeFunctionKey || c == NSEndFunctionKey || c == '\t');
    NSView *app = app_view(self.window);
    if (reading || g_typing || !app) return NO;
    [self.window makeFirstResponder:app];
    [NSApp postEvent:e atStart:YES];
    return YES;
}
- (void)keyDown:(NSEvent *)e { if (![self hands_back:e]) [super keyDown:e]; }
- (BOOL)performKeyEquivalent:(NSEvent *)e {
    NSResponder *r = self.window.firstResponder;
    if (![r isKindOfClass:NSView.class] || ![(NSView *)r isDescendantOf:self]) return NO;
    // Paste without its styling, as everywhere else on the Mac. The menu has no line for it.
    if (g_typing && (e.modifierFlags & NSEventModifierFlagShift) && [e.charactersIgnoringModifiers.lowercaseString isEqualToString:@"v"]) return [NSApp sendAction:@selector(pasteAsPlainText:) to:self from:nil];
    return [self hands_back:e] ? YES : [super performKeyEquivalent:e];
}
// Files dropped or pasted here are attached by the app, which reads them itself.
- (BOOL)take:(NSPasteboard *)p {
    NSArray<NSURL *> *files = [p readObjectsForClasses:@[NSURL.class] options:@{ NSPasteboardURLReadingFileURLsOnlyKey: @YES }];
    for (NSURL *u in files) tell([@"file " stringByAppendingString:u.path]);
    return files.count > 0;
}
- (BOOL)brings_files:(id<NSDraggingInfo>)i { return [i.draggingPasteboard canReadObjectForClasses:@[NSURL.class] options:@{ NSPasteboardURLReadingFileURLsOnlyKey: @YES }]; }
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)i { return [self brings_files:i] ? NSDragOperationCopy : [super draggingEntered:i]; }
- (NSDragOperation)draggingUpdated:(id<NSDraggingInfo>)i { return [self brings_files:i] ? NSDragOperationCopy : [super draggingUpdated:i]; }
- (BOOL)performDragOperation:(id<NSDraggingInfo>)i { return [self take:i.draggingPasteboard] || [super performDragOperation:i]; }
// The Edit menu asks for these by name, and a web view does not answer to them by itself.
- (void)undo:(id)sender { [self.undoManager undo]; }
- (void)redo:(id)sender { [self.undoManager redo]; }
- (void)paste:(id)sender { if (!g_typing || ![self take:NSPasteboard.generalPasteboard]) [super paste:sender]; }
@end

static BloodmailReader *g_reader;
static BOOL g_ready;
static NSString *g_waiting;

// Shows the app's keys but never acts on them. The app does, because it knows when a letter is a command,
// when it is being typed, and when it is being chosen as a new key.
@interface QuietMenu : NSMenu
@end
@implementation QuietMenu
- (BOOL)performKeyEquivalent:(NSEvent *)e { return NO; }
@end

// Sparkle, when the app was packaged with it: it looks for a new version once a day and installs only what our
// key has signed. It is loaded by name, so the app also builds and runs without it.
@protocol Updates
- (instancetype)initWithStartingUpdater:(BOOL)start updaterDelegate:(id)u userDriverDelegate:(id)d;
- (void)checkForUpdates:(id)sender;
@end
static id<Updates> g_updates;
static void start_updates(void) {
    NSBundle *app = NSBundle.mainBundle;
    if (![app objectForInfoDictionaryKey:@"SUFeedURL"]) return;
    if (![[NSBundle bundleWithPath:[app.privateFrameworksPath stringByAppendingPathComponent:@"Sparkle.framework"]] load]) return;
    Class c = NSClassFromString(@"SPUStandardUpdaterController");
    g_updates = [(id<Updates>)[c alloc] initWithStartingUpdater:YES updaterDelegate:nil userDriverDelegate:nil];
}

@interface BloodmailHelper : NSObject <WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler, QLPreviewPanelDataSource>
@property NSURL *look;
@end
static NSString *g_look = @"dark"; // auto, light or dark
static BOOL night(void) { return [[NSApp.effectiveAppearance bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]] isEqualToString:NSAppearanceNameDarkAqua]; }

@implementation BloodmailHelper
- (void)userContentController:(WKUserContentController *)c didReceiveScriptMessage:(WKScriptMessage *)m {
    if (!m.frameInfo.isMainFrame || ![m.body isKindOfClass:NSString.class]) return;
    NSString *s = m.body;
    if ([s hasPrefix:@"typing "]) { g_typing = [s hasSuffix:@"1"]; return; }
    if ([s isEqualToString:@"done"]) { g_typing = NO; [g_reader.window makeFirstResponder:app_view(g_reader.window)]; return; }
    // Only macOS itself may name a file to read, choose from a menu or say how things stand.
    for (NSString *p in @[@"file ", @"do ", @"go ", @"menu ", @"dock ", @"mac "]) if ([s hasPrefix:p]) return;
    if (![s isEqualToString:@"ready"]) { tell(s); return; }
    g_ready = YES;
    if (g_waiting) { NSString *w = g_waiting; g_waiting = nil; [self show:w]; }
}
- (void)show:(NSString *)json {
    [g_reader callAsyncJavaScript:@"show(JSON.parse(json))" arguments:@{ @"json": json } inFrame:nil inContentWorld:WKContentWorld.pageWorld
                completionHandler:^(id r, NSError *e) { if (e) NSLog(@"bloodmail: the reader failed: %@", e); }];
}
// Nothing but our own page and the blank frames inside it is ever loaded here.
- (void)webView:(WKWebView *)w decidePolicyForNavigationAction:(WKNavigationAction *)a decisionHandler:(void (^)(WKNavigationActionPolicy))answer {
    NSURL *u = a.request.URL;
    BOOL ours = [u.scheme isEqualToString:@"about"] || (!g_ready && a.targetFrame.isMainFrame);
    if (a.navigationType == WKNavigationTypeLinkActivated && !ours) tell([@"open " stringByAppendingString:u.absoluteString]);
    answer(ours ? WKNavigationActionPolicyAllow : WKNavigationActionPolicyCancel);
}
- (WKWebView *)webView:(WKWebView *)w createWebViewWithConfiguration:(WKWebViewConfiguration *)c forNavigationAction:(WKNavigationAction *)a windowFeatures:(WKWindowFeatures *)f {
    if (a.request.URL.absoluteString.length) tell([@"open " stringByAppendingString:a.request.URL.absoluteString]);
    return nil;
}
// WebKit runs pages in another process. If that one dies, start again with what was on screen.
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)w { g_ready = NO; [w loadHTMLString:@(kPage) baseURL:[NSURL URLWithString:@"https://reader.invalid/"]]; tell(@"again"); }

// ---- the Dock

- (void)dock:(NSMenuItem *)i {
    if (i.tag == 0) come_forward();
    tell([@"dock " stringByAppendingString:i.representedObject]);
}

// ---- the menu bar

- (void)observeValueForKeyPath:(NSString *)p ofObject:(id)o change:(NSDictionary *)c context:(void *)x { [self report]; }
- (void)menus:(NSNotification *)n {
    [NSApp addObserver:self forKeyPath:@"effectiveAppearance" options:0 context:NULL];
    NSMenu *app = NSApp.mainMenu.itemArray.firstObject.submenu;
    if (!app) return;
    NSMenu *looks = [[NSMenu alloc] initWithTitle:@"Appearance"];
    for (NSArray<NSString *> *l in @[@[@"Match System", @"auto"], @[@"Light", @"light"], @[@"Dark", @"dark"]]) {
        NSMenuItem *i = [looks addItemWithTitle:l[0] action:@selector(dock:) keyEquivalent:@""];
        i.target = self; i.representedObject = l[1]; i.tag = 1;
    }
    NSMenuItem *about = [[NSMenuItem alloc] initWithTitle:@"About Bloodmail" action:@selector(orderFrontStandardAboutPanel:) keyEquivalent:@""];
    NSMenuItem *settings = [[NSMenuItem alloc] initWithTitle:@"Settings…" action:@selector(dock:) keyEquivalent:@","];
    settings.target = self; settings.representedObject = @"settings";
    NSMenuItem *look = [[NSMenuItem alloc] initWithTitle:@"Appearance" action:nil keyEquivalent:@""];
    look.submenu = looks;
    NSInteger at = 0;
    for (NSMenuItem *i in @[about, NSMenuItem.separatorItem, settings, look, NSMenuItem.separatorItem]) [app insertItem:i atIndex:at++];
    start_updates();
    if (g_updates) {
        NSMenuItem *check = [[NSMenuItem alloc] initWithTitle:@"Check for Updates…" action:@selector(checkForUpdates:) keyEquivalent:@""];
        check.target = g_updates;
        [app insertItem:check atIndex:1];
    }
    // macOS adds its own search box to the menu it is told is Help.
    NSMenu *help = [[NSMenu alloc] initWithTitle:@"Help"];
    for (NSArray<NSString *> *l in @[@[@"Hotkeys", @"hotkeys"], @[@"Report a Bug…", @"bug"], @[@"Suggest an Idea…", @"idea"]]) {
        NSMenuItem *i = [help addItemWithTitle:l[0] action:@selector(dock:) keyEquivalent:@""];
        i.target = self; i.representedObject = l[1];
    }
    NSMenuItem *top = [[NSMenuItem alloc] initWithTitle:@"Help" action:nil keyEquivalent:@""];
    top.submenu = help;
    [NSApp.mainMenu addItem:top];
    NSApp.helpMenu = help;
}
- (BOOL)validateMenuItem:(NSMenuItem *)i {
    if (i.action == @selector(dock:)) i.state = [i.representedObject isEqual:g_look] ? NSControlStateValueOn : NSControlStateValueOff;
    return YES;
}
- (void)chose:(NSMenuItem *)i { tell(i.representedObject); }


// ---- looking at attachments

- (NSInteger)numberOfPreviewItemsInPreviewPanel:(QLPreviewPanel *)p { return self.look ? 1 : 0; }
- (id<QLPreviewItem>)previewPanel:(QLPreviewPanel *)p previewItemAtIndex:(NSInteger)i { return self.look; }

// ---- what the app can know about this Mac

// "mac " and four digits: opens at login, handles mail links, may notify, is dark.
- (void)report {
    if (!NSBundle.mainBundle.bundleIdentifier) return;
    BOOL login = SMAppService.mainAppService.status == SMAppServiceStatusEnabled;
    NSURL *app = [NSWorkspace.sharedWorkspace URLForApplicationToOpenURL:[NSURL URLWithString:@"mailto:a@b.c"]];
    BOOL links = [app.URLByStandardizingPath isEqual:NSBundle.mainBundle.bundleURL.URLByStandardizingPath];
    [UNUserNotificationCenter.currentNotificationCenter getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *s) {
        // Not asked yet is not a refusal.
        BOOL notify = s.authorizationStatus != UNAuthorizationStatusDenied;
        dispatch_async(dispatch_get_main_queue(), ^{ tell([NSString stringWithFormat:@"mac %d%d%d%d", login, links, notify, night()]); });
    }];
}
@end

static BloodmailHelper *g_helper;
static NSArray<NSString *> *g_dock;

static NSMenu *dock_menu(id self, SEL _cmd, NSApplication *app) {
    NSMenu *m = [[NSMenu alloc] init];
    for (NSString *line in g_dock) {
        NSArray<NSString *> *p = [line componentsSeparatedByString:@"\t"];
        if (p.count < 3) { [m addItem:NSMenuItem.separatorItem]; continue; }
        NSMenuItem *i = [m addItemWithTitle:p[0] action:@selector(dock:) keyEquivalent:@""];
        i.target = g_helper;
        i.representedObject = p[1];
        i.tag = p[2].integerValue;
    }
    return m;
}

// ---- called by the app

static NSString *text(const uint8_t *p, uint64_t n) { return [[NSString alloc] initWithBytes:p length:n encoding:NSUTF8StringEncoding] ?: @""; }

// What VoiceOver finds under the pointer. The toolkit answers with the topmost box, which may be one that only
// arranges others and lies over the whole window. This looks through those to what can be read or pressed, and
// answers with the button instead of the words on it, which do nothing when pressed.
static BOOL only_shows(id e) { return [@[NSAccessibilityStaticTextRole, NSAccessibilityImageRole, NSAccessibilityGroupRole] containsObject:[e accessibilityRole]]; }
static id pointed_at(id self, SEL _cmd, NSPoint p) {
    for (id kid in [[self accessibilityChildren] reverseObjectEnumerator]) {
        id hit = [kid accessibilityHitTest:p];
        if (hit) return [[self accessibilityRole] isEqualToString:NSAccessibilityButtonRole] && only_shows(hit) ? self : hit;
    }
    if ([[self accessibilityRole] isEqualToString:NSAccessibilityGroupRole] && ![[self accessibilityLabel] length]) return nil;
    return NSPointInRect(p, [self accessibilityFrame]) ? self : nil;
}

// The red button and Command-W put the app away; mail keeps arriving. Command-Q still quits.
static BOOL close_hides(id self, SEL _cmd, NSWindow *w) { [NSApp hide:nil]; return NO; }

static void open_urls(id self, SEL _cmd, NSApplication *app, NSArray<NSURL *> *urls) {
    for (NSURL *u in urls) tell([@"open " stringByAppendingString:u.absoluteString]);
    come_forward();
}

// Once the pointer has been under another app's see-through window, such as one around the notch, macOS sends its
// moves to no window at all until the next click, and the toolkit drops those. Where ours is the window that
// shows, they are ours. The last one, when it no longer is, says that the pointer has left.
static NSEvent *claimed(NSEvent *e) {
    static BOOL ours;
    NSWindow *win = g_reader.window;
    if (e.window || !win) { ours = e.window && e.window == win; return e; }
    BOOL was = ours;
    NSPoint p = e.locationInWindow; // On the screen, for want of a window.
    ours = win.isVisible && NSPointInRect(p, win.frame) && [NSWindow windowNumberAtPoint:p belowWindowWithWindowNumber:0] == win.windowNumber;
    if (!ours && !was) return e;
    [NSApp postEvent:[NSEvent mouseEventWithType:NSEventTypeMouseMoved location:ours ? [win convertPointFromScreen:p] : NSMakePoint(-1, -1) modifierFlags:e.modifierFlags
                                       timestamp:e.timestamp windowNumber:win.windowNumber context:nil eventNumber:0 clickCount:0 pressure:0] atStart:YES];
    return nil;
}

// Call before the first window: a mail link may be what started the app.
void bloodmail_mac_start(int32_t bell) {
    g_bell = bell;
    g_news = [NSMutableArray array];
    g_helper = [BloodmailHelper new];
    // macOS slows down apps with no window in front, which is when new mail matters most. This stops
    // that without keeping the Mac awake.
    static id<NSObject> watching;
    watching = [NSProcessInfo.processInfo beginActivityWithOptions:NSActivityUserInitiatedAllowingIdleSystemSleep reason:@"Watching for new mail"];
    (void)watching; // Held for as long as the app runs.
    [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskMouseMoved handler:^NSEvent *(NSEvent *e) { return claimed(e); }];
    // The toolkit has made its own menus by the time the app says it has launched.
    [NSNotificationCenter.defaultCenter addObserver:g_helper selector:@selector(menus:) name:NSApplicationDidFinishLaunchingNotification object:nil];
    method_setImplementation(class_getInstanceMethod(NSClassFromString(@"UiA11yElement"), @selector(accessibilityHitTest:)), (IMP)pointed_at);
    Class d = NSClassFromString(@"UiAppDelegate");
    class_addMethod(d, @selector(applicationDockMenu:), (IMP)dock_menu, "@@:@");
    class_addMethod(d, @selector(application:openURLs:), (IMP)open_urls, "v@:@@");
}

// "login" and "links" flip or claim what they name, "update" looks for a new version, "look x" ticks a theme in the menu; anything else only
// asks for a fresh report.
void bloodmail_mac_set(const uint8_t *name, uint64_t len) {
    NSString *s = text(name, len);
    if ([s hasPrefix:@"look "]) g_look = [s substringFromIndex:5];
    if ([s isEqualToString:@"login"]) {
        SMAppService *me = SMAppService.mainAppService;
        NSError *e = nil;
        if (me.status == SMAppServiceStatusEnabled) [me unregisterAndReturnError:&e]; else [me registerAndReturnError:&e];
        if (e) tell(@"failed macOS did not allow that. Check Login Items in System Settings.");
    }
    if ([s isEqualToString:@"update"]) { if (g_updates) [g_updates checkForUpdates:nil]; else tell(@"failed This copy was built without the updater."); return; }
    if ([s isEqualToString:@"links"]) {
        [NSWorkspace.sharedWorkspace setDefaultApplicationAtURL:NSBundle.mainBundle.bundleURL toOpenURLsWithScheme:@"mailto" completionHandler:^(NSError *e) { dispatch_async(dispatch_get_main_queue(), ^{ [g_helper report]; }); }];
        return;
    }
    [g_helper report];
}

// Shows a file without running anything in it.
void bloodmail_mac_look(const uint8_t *path, uint64_t len) {
    g_helper.look = [NSURL fileURLWithPath:text(path, len)];
    QLPreviewPanel *p = QLPreviewPanel.sharedPreviewPanel;
    p.dataSource = g_helper;
    [p reloadData];
    [p makeKeyAndOrderFront:nil];
}

void bloodmail_mac_print(void) {
    if (!g_ready || g_reader.hidden) return;
    NSPrintInfo *i = [NSPrintInfo.sharedPrintInfo copy];
    i.horizontalPagination = NSPrintingPaginationModeFit;
    i.verticallyCentered = NO;
    i.topMargin = i.bottomMargin = i.leftMargin = i.rightMargin = 36;
    NSPrintOperation *op = [g_reader printOperationWithPrintInfo:i];
    op.view.frame = g_reader.bounds; // WebKit prints blank pages without a size.
    [op runOperationModalForWindow:g_reader.window delegate:nil didRunSelector:nil contextInfo:nil];
}

// Runs one of the page's own functions, giving it the keyboard first if `focus` is set.
void bloodmail_mac_run(const uint8_t *js, uint64_t len, int32_t focus) {
    if (!g_ready || g_reader.hidden) return;
    if (focus) [g_reader.window makeFirstResponder:g_reader];
    [g_reader evaluateJavaScript:text(js, len) completionHandler:nil];
}

// Lines of "title<tab>name<tab>1 to stay in the background"; an empty line is a divider.
void bloodmail_mac_dock(const uint8_t *lines, uint64_t len) {
    g_dock = [text(lines, len) componentsSeparatedByString:@"\n"];
}

// "cmd shift k" on a menu item, as the Mac writes it.
static void show_key(NSMenuItem *i, NSString *key) {
    NSArray<NSString *> *w = [key componentsSeparatedByString:@" "];
    NSString *last = w.lastObject;
    if (!last.length) return;
    NSEventModifierFlags f = 0;
    if ([w containsObject:@"cmd"]) f |= NSEventModifierFlagCommand;
    if ([w containsObject:@"shift"]) f |= NSEventModifierFlagShift;
    if ([w containsObject:@"opt"]) f |= NSEventModifierFlagOption;
    if ([w containsObject:@"ctrl"]) f |= NSEventModifierFlagControl;
    if (last.length > 1 && [last hasPrefix:@"f"]) last = [NSString stringWithFormat:@"%C", (unichar)(NSF1FunctionKey + [last substringFromIndex:1].intValue - 1)];
    i.keyEquivalent = last;
    i.keyEquivalentModifierMask = f;
}

// Fills File, Mailbox and Message, and the top of View. See `Sys.menus` for the lines.
void bloodmail_mac_menus(const uint8_t *lines, uint64_t len) {
    NSMenu *bar = NSApp.mainMenu;
    if (!bar) return;
    NSMutableDictionary<NSString *, NSMenu *> *all = [NSMutableDictionary dictionary];
    for (NSMenuItem *i in bar.itemArray) if (i.submenu.title.length) all[i.submenu.title] = i.submenu;
    NSMutableDictionary<NSString *, NSNumber *> *next = [NSMutableDictionary dictionary];
    const NSInteger ours = 77;
    for (NSString *line in [text(lines, len) componentsSeparatedByString:@"\n"]) {
        NSArray<NSString *> *p = [line componentsSeparatedByString:@"\t"];
        NSMenu *m = all[p[0]];
        if (!m) {
            m = [[QuietMenu alloc] initWithTitle:p[0]];
            m.autoenablesItems = NO;
            NSMenuItem *top = [[NSMenuItem alloc] initWithTitle:p[0] action:nil keyEquivalent:@""];
            top.submenu = m;
            // File comes after the app's own menu, the others before Window.
            NSInteger window = [bar indexOfItemWithSubmenu:all[@"Window"]];
            [bar insertItem:top atIndex:[p[0] isEqualToString:@"File"] ? 1 : window < 0 ? bar.numberOfItems : window];
            all[p[0]] = m;
        }
        if (!next[p[0]]) {
            for (NSMenuItem *i in [m.itemArray copy]) if (i.tag == ours) [m removeItem:i];
            next[p[0]] = @0;
            // What the menu had already stays below.
            if (m.numberOfItems) { NSMenuItem *d = NSMenuItem.separatorItem; d.tag = ours; [m insertItem:d atIndex:0]; }
        }
        NSMenuItem *i = p.count < 5 ? NSMenuItem.separatorItem : [[NSMenuItem alloc] initWithTitle:p[1] action:@selector(chose:) keyEquivalent:@""];
        i.tag = ours;
        if (p.count >= 5) {
            i.target = g_helper;
            i.representedObject = p[2];
            show_key(i, p[3]);
            i.enabled = ![p[4] isEqualToString:@"0"];
            i.state = [p[4] isEqualToString:@"2"] ? NSControlStateValueOn : NSControlStateValueOff;
        }
        [m insertItem:i atIndex:next[p[0]].integerValue];
        next[p[0]] = @(next[p[0]].integerValue + 1);
    }
}

// Puts the reader at this place in the window, in points from its top left, or hides it.
void bloodmail_mac_place(double x, double y, double w, double h, int32_t shown) {
    if (!g_reader) {
        NSWindow *win = nil;
        for (NSWindow *c in NSApp.windows) if (app_view(c)) win = c;
        if (!win) return;
        // Misspelled words are underlined as you write, unless you have turned that off.
        [NSUserDefaults.standardUserDefaults registerDefaults:@{ @"WebContinuousSpellCheckingEnabled": @YES }];
        WKWebViewConfiguration *c = [WKWebViewConfiguration new];
        c.websiteDataStore = WKWebsiteDataStore.nonPersistentDataStore;
        c.preferences.javaScriptCanOpenWindowsAutomatically = NO;
        [c.userContentController addScriptMessageHandler:g_helper name:@"app"];
        g_reader = [[BloodmailReader alloc] initWithFrame:NSMakeRect(0, 0, 100, 100) configuration:c];
        g_reader.navigationDelegate = g_helper;
        g_reader.UIDelegate = g_helper;
        g_reader.hidden = YES;
        // Mail decides its own colours; without this a dark Mac would ask it for dark ones.
        g_reader.appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua];
        g_reader.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
        [g_reader setValue:@NO forKey:@"drawsBackground"];
        class_replaceMethod([win.delegate class], @selector(windowShouldClose:), (IMP)close_hides, "c@:@");
        [NSNotificationCenter.defaultCenter addObserver:g_helper selector:@selector(report) name:NSWindowDidBecomeKeyNotification object:win];
        [g_helper report];
        [win setFrameAutosaveName:@"main"]; // Opens where, and as large as, it was left.
        [win.contentView addSubview:g_reader positioned:NSWindowAbove relativeTo:app_view(win)];
        [g_reader loadHTMLString:@(kPage) baseURL:[NSURL URLWithString:@"https://reader.invalid/"]];
    }
    NSRect f = NSMakeRect(x, NSHeight(g_reader.superview.bounds) - y - h, w, h);
    if (shown && !NSEqualRects(f, g_reader.frame)) g_reader.frame = f;
    if (g_reader.hidden == (shown != 0)) {
        NSResponder *r = g_reader.window.firstResponder;
        if (!shown && [r isKindOfClass:NSView.class] && [(NSView *)r isDescendantOf:g_reader]) [g_reader.window makeFirstResponder:app_view(g_reader.window)];
        g_reader.hidden = !shown;
    }
}

// Holds the window still while something in its title bar can be dragged.
void bloodmail_mac_still(int32_t on) { g_reader.window.movable = !on; }

void bloodmail_mac_show(const uint8_t *json, uint64_t len) {
    NSString *s = text(json, len);
    if (g_ready) [g_helper show:s]; else g_waiting = s;
}

// Copies the oldest line of news into `out` and returns its length, or 0 when there is none. One
// longer than `cap` stays where it is, for a second call with more room.
// The letter as RGBA with straight alpha, 212 by 182. Returns the bytes written, or 0.
uint64_t bloodmail_mac_letter(uint8_t *out, uint64_t cap) {
    NSBitmapImageRep *r = [NSBitmapImageRep imageRepWithData:[NSData dataWithBytes:kLetter length:sizeof kLetter]];
    uint64_t row = (uint64_t)r.pixelsWide * 4, n = row * (uint64_t)r.pixelsHigh;
    if (!r || r.bitsPerPixel != 32 || !(r.bitmapFormat & NSBitmapFormatAlphaNonpremultiplied) || n != cap) return 0;
    for (uint64_t y = 0; y < (uint64_t)r.pixelsHigh; y++) memcpy(out + y * row, r.bitmapData + y * (uint64_t)r.bytesPerRow, row);
    return n;
}

uint64_t bloodmail_mac_news(uint8_t *out, uint64_t cap) {
    while (g_news.count > 0) {
        NSData *d = [g_news[0] dataUsingEncoding:NSUTF8StringEncoding];
        if (d.length > cap) return d.length;
        [g_news removeObjectAtIndex:0];
        if (d.length == 0) continue;
        memcpy(out, d.bytes, d.length);
        return d.length;
    }
    return 0;
}
