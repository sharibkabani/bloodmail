// Clicks in the real reader with real mouse events. Run: sh test/mac/run.sh
#import <AppKit/AppKit.h>
#import <WebKit/WebKit.h>
#include <sys/socket.h>
#include <unistd.h>

void bloodmail_mac_start(int32_t bell);
uint64_t bloodmail_mac_letter(uint8_t *out, uint64_t cap);
void bloodmail_mac_place(double x, double y, double w, double h, int32_t shown);
void bloodmail_mac_show(const uint8_t *json, uint64_t len);
void bloodmail_mac_menus(const uint8_t *lines, uint64_t len);
uint64_t bloodmail_mac_news(uint8_t *out, uint64_t cap);

// Stands in for the app's own drawing surface, which the reader looks for by name.
@interface UiMetalView : NSView @end
@implementation UiMetalView @end

// WebKit only edits in the active window. This one says it is, so the test need not take the keyboard from you.
@interface ActiveWindow : NSWindow @end
@implementation ActiveWindow
- (BOOL)isKeyWindow { return YES; }
- (BOOL)isMainWindow { return YES; }
@end

static NSWindow *win;
static WKWebView *web;
@interface WKWebView (Test)
- (void)paste:(id)sender;
- (void)undo:(id)sender;
@end
static int failed = 0;

static void spin(double s) { [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:s]]; }
static NSString *news(void) { static uint8_t b[1 << 20]; uint64_t n = bloodmail_mac_news(b, sizeof b); return n ? [[NSString alloc] initWithBytes:b length:n encoding:NSUTF8StringEncoding] : nil; }

static id run(NSString *js) {
    __block id out = nil; __block BOOL done = NO;
    [web callAsyncJavaScript:js arguments:nil inFrame:nil inContentWorld:WKContentWorld.pageWorld completionHandler:^(id r, NSError *e) { if (e) NSLog(@"js: %@", e); out = r; done = YES; }];
    while (!done) spin(0.01);
    return out;
}

// Straight to the view: a window in the background would spend the first click on coming forward.
static void click(NSPoint page) {
    NSPoint p = [web convertPoint:NSMakePoint(page.x, web.isFlipped ? page.y : NSHeight(web.bounds) - page.y) toView:nil];
    NSEvent *(^at)(NSEventType) = ^(NSEventType t) { return [NSEvent mouseEventWithType:t location:p modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:win.windowNumber context:nil eventNumber:1 clickCount:1 pressure:t == NSEventTypeLeftMouseDown]; };
    [web mouseMoved:at(NSEventTypeMouseMoved)];
    spin(0.05);
    [web mouseDown:at(NSEventTypeLeftMouseDown)];
    spin(0.05);
    [web mouseUp:at(NSEventTypeLeftMouseUp)];
    spin(0.5);
}

// Clicks the middle of the link called `name`, wherever it is, and says what the app heard.
static NSString *press(NSString *name) {
    NSArray *at = run([NSString stringWithFormat:@"const want = %@;"
        "for (const f of [null, ...document.querySelectorAll('iframe')]) { const d = f ? f.contentDocument : document; for (const a of d.querySelectorAll('a, button')) if (a.textContent.trim() === want) {"
        " a.scrollIntoView({block: 'center'}); const r = a.getBoundingClientRect(), o = f ? f.getBoundingClientRect() : {x: 0, y: 0, width: 1}; const k = f ? o.width / f.offsetWidth : 1;"
        " return [o.x + (r.x + r.width / 2) * k, o.y + (r.y + r.height / 2) * k]; } } return null",
        [[NSString alloc] initWithData:[NSJSONSerialization dataWithJSONObject:name options:NSJSONWritingFragmentsAllowed error:nil] encoding:NSUTF8StringEncoding]]);
    if (![at isKindOfClass:NSArray.class]) return @"(no such link)";
    while (news()) {}
    click(NSMakePoint([at[0] doubleValue], [at[1] doubleValue]));
    return news() ?: @"(nothing)";
}

static void expect(NSString *name, NSString *want) {
    NSString *got = press(name);
    BOOL ok = [got isEqualToString:want];
    if (!ok) failed++;
    printf("  %s %s -> %s\n", ok ? "ok  " : "FAIL", name.UTF8String, got.UTF8String);
}

// ---- writing

// Stands in for a drag from the Finder.
@interface Dropping : NSObject
@property NSPasteboard *board;
@end
@implementation Dropping
- (NSPasteboard *)draggingPasteboard { return self.board; }
@end

static void check(BOOL ok, NSString *what, NSString *got) { if (!ok) failed++; printf("  %s %s%s%s\n", ok ? "ok  " : "FAIL", what.UTF8String, ok ? "" : " -> ", ok ? "" : got.UTF8String); }

static void open_draft(NSDictionary *more) {
    NSMutableDictionary *w = [@{ @"id": @1, @"html": @"", @"start": @"", @"old": @"", @"lead": @"", @"cite": @NO, @"sign": @"", @"signing": @NO, @"pictures": @YES, @"inlines": @[] } mutableCopy];
    [w addEntriesFromDictionary:more];
    NSDictionary *d = @{ @"key": @"w", @"subject": @"s", @"dark": @YES, @"accent": @"#e0404c", @"link": @"#a8141f", @"zoom": @100, @"items": @[], @"write": more ? w : NSNull.null };
    NSData *j = [NSJSONSerialization dataWithJSONObject:d options:0 error:nil];
    bloodmail_mac_show(j.bytes, j.length);
    spin(0.4);
}

// Real keys, sent to the view that has the keyboard. `mods` is for shortcuts.
static void type(NSString *text, NSEventModifierFlags mods) {
    [text enumerateSubstringsInRange:NSMakeRange(0, text.length) options:NSStringEnumerationByComposedCharacterSequences usingBlock:^(NSString *c, NSRange r, NSRange e, BOOL *stop) {
        unsigned short code = [c isEqualToString:@"\r"] ? 36 : [c isEqualToString:@"\t"] ? 48 : [c isEqualToString:@"\x7f"] ? 51 : [c isEqualToString:@"\x1b"] ? 53 : [@{ @"b": @11, @"i": @34, @"u": @32, @"k": @40, @"z": @6, @"v": @9, @"a": @0, @"8": @28, @"7": @26, @"9": @25, @"x": @7 }[c] unsignedShortValue];
        for (NSNumber *t in @[@(NSEventTypeKeyDown), @(NSEventTypeKeyUp)]) {
            NSEvent *k = [NSEvent keyEventWithType:t.unsignedIntegerValue location:NSZeroPoint modifierFlags:mods timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:win.windowNumber context:nil characters:c charactersIgnoringModifiers:c isARepeat:NO keyCode:code];
            if (t.unsignedIntegerValue == NSEventTypeKeyUp) [web keyUp:k]; else if (!mods || ![web performKeyEquivalent:k]) [web keyDown:k];
        }
        spin(0.03);
    }];
    spin(0.1);
}

// The last thing the page said that starts with `what`, forgetting the rest.
static NSString *heard(NSString *what) { spin(0.35); NSString *last = nil; for (NSString *n; (n = news());) if ([n hasPrefix:what]) last = n; return last; }
static NSString *html(void) {
    NSString *w = heard(@"wrote ");
    // WebKit types a space beside other markup as one that does not break, as every web editor does.
    NSDictionary *d = w ? [NSJSONSerialization JSONObjectWithData:[[w substringFromIndex:6] dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil] : nil;
    return [d[@"html"] stringByReplacingOccurrencesOfString:@"&nbsp;" withString:@" "] ?: @"(nothing)";
}
static void is(NSString *what, NSString *want) { NSString *got = html(); check([got isEqualToString:want], what, got); }
static void has(NSString *what, NSArray<NSString *> *want, NSArray<NSString *> *never) {
    NSString *got = html(); BOOL ok = YES;
    for (NSString *w in want) ok = ok && [got containsString:w];
    for (NSString *n in never) ok = ok && ![got containsString:n];
    check(ok, what, got);
}
static void board(NSString *type, id value) { NSPasteboard *p = NSPasteboard.generalPasteboard; [p clearContents]; if ([value isKindOfClass:NSData.class]) [p setData:value forType:type]; else [p setString:value forType:type]; }
static void fresh(void) { open_draft(nil); open_draft(@{}); [win makeFirstResponder:web]; run(@"typeHere(); return 1"); spin(0.2); while (news()) {} }

static void writing(void) {
    // Put back what was on the clipboard, whatever it was.
    NSMutableArray *kept = [NSMutableArray array];
    for (NSPasteboardItem *i in NSPasteboard.generalPasteboard.pasteboardItems) { NSPasteboardItem *c = [NSPasteboardItem new]; for (NSString *t in i.types) { NSData *d = [i dataForType:t]; if (d) [c setData:d forType:t]; } [kept addObject:c]; }
    [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidBecomeKeyNotification object:win];
    fresh();
    type(@"Hello you", 0);
    is(@"typing", @"<div>Hello you</div>");
    type(@"\r", 0); type(@"b", NSEventModifierFlagCommand); type(@"bold", 0); type(@"b", NSEventModifierFlagCommand); type(@" plain", 0);
    is(@"a new line, and bold by key", @"<div>Hello you</div><div><b>bold</b> plain</div>");
    type(@"\r", 0); type(@"8", NSEventModifierFlagCommand | NSEventModifierFlagShift); type(@"one\rtwo", 0);
    has(@"bullets by key", @[@"<ul><li>one</li><li>two</li></ul>"], @[@"style="]);
    type(@"\r\r", 0); type(@"See example.org/plan now", 0);
    has(@"typed addresses become links", @[@"<a href=\"https://example.org/plan\">example.org/plan</a>"], @[@"style="]);
    fresh();
    type(@"read this", 0); type(@"a", NSEventModifierFlagCommand); run(@"pen.d.getSelection().selectAllChildren(pen.d.body); return 1");
    type(@"k", NSEventModifierFlagCommand);
    check([run(@"return !url.hidden && document.activeElement === url") boolValue], @"Command-K opens the link box", @"it did not");
    run(@"url.value = 'example.org/x'; url.onkeydown({ key: 'Enter', preventDefault() {} }); return 1");
    has(@"and makes the link", @[@"<a href=\"https://example.org/x\">read this</a>"], @[]);
    fresh();
    type(@"one ", 0); type(@"b", NSEventModifierFlagCommand); type(@"two", 0); html();
    type(@"z", NSEventModifierFlagCommand);
    NSString *back = html();
    check(![back containsString:@"two"] && [back containsString:@"one"], @"Command-Z takes back", back);
    type(@"z", NSEventModifierFlagCommand | NSEventModifierFlagShift);
    has(@"and Shift-Command-Z brings back", @[@"<b>two</b>"], @[]);
    [NSApp sendAction:@selector(undo:) to:web from:nil]; spin(0.2);
    NSString *menu = html();
    check(![menu containsString:@"two"], @"so does the Edit menu", menu);
    fresh();
    type(@"start end", 0);
    [win makeFirstResponder:[win.contentView.subviews firstObject]]; spin(0.2);
    [win makeFirstResponder:web]; run(@"typeHere(); return 1"); spin(0.2);
    type(@"!", 0);
    is(@"coming back lands where you left off", @"<div>start end!</div>");
    // macOS corrects a word as you leave it. You still come back to where you were.
    fresh(); type(@"see teh", 0);
    [win makeFirstResponder:[win.contentView.subviews firstObject]]; spin(0.2);
    run(@"const t = pen.d.body.firstChild.firstChild; t.deleteData(4, 3); t.insertData(4, 'the'); return 1");
    [win makeFirstResponder:web]; run(@"typeHere(); return 1"); spin(0.2); type(@"!", 0);
    is(@"even when the last word was corrected meanwhile", @"<div>see the!</div>");
    fresh(); type(@"start end!", 0);
    // The window goes behind another and a click brings it back. Typing still lands in the message.
    [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidResignKeyNotification object:win]; spin(0.2);
    type(@" two three", 0); html(); type(@"z", NSEventModifierFlagCommand);
    is(@"one undo takes back one word", @"<div>start end! two </div>");
    NSPasteboard *drag = [NSPasteboard pasteboardWithUniqueName];
    [drag writeObjects:@[[NSURL fileURLWithPath:@"/etc/hosts"], [NSURL fileURLWithPath:@"/etc/shells"]]];
    Dropping *drop = [Dropping new]; drop.board = drag;
    BOOL welcome = [web draggingEntered:(id)drop] == NSDragOperationCopy && [web performDragOperation:(id)drop];
    spin(0.2);
    NSMutableArray *got = [NSMutableArray array]; for (NSString *n; (n = news());) if ([n hasPrefix:@"file "]) [got addObject:n];
    check(welcome && [got isEqual:@[@"file /etc/hosts", @"file /etc/shells"]], @"dropped files are attached", got.description);
    [drag releaseGlobally];
    // Pasting brings words, links and emphasis, not fonts, colours, scripts or trackers.
    fresh();
    board(NSPasteboardTypeHTML, @"<meta charset=utf-8><b style=\"font-weight:normal\" id=docs-internal-guid-1><p style=\"color:red;font-family:Papyrus\"><span style=\"font-weight:700\">Big</span> and <span style=\"font-style:italic\">slanted</span> <a href=\"https://example.org/a\" onclick=\"x()\">link</a><img src=https://t.example/p.gif></p></b><script>alert(1)</script>");
    [web paste:nil]; spin(0.3);
    has(@"pasting from a document", @[@"<b>Big</b> and <i>slanted</i> <a href=\"https://example.org/a\">link</a>"], @[@"Papyrus", @"style=", @"script", @"onclick", @"<img", @"docs-internal"]);
    fresh();
    board(NSPasteboardTypeString, @"line one\nline <two>");
    [web paste:nil]; spin(0.3);
    has(@"pasting plain text", @[@"line one", @"line &lt;two&gt;"], @[]);
    // A picture: shown at once, handed over by name, and sent by name.
    fresh();
    NSBitmapImageRep *dot = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:40 pixelsHigh:20 bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
    board(NSPasteboardTypePNG, [dot representationUsingType:NSBitmapImageFileTypePNG properties:@{}]);
    [web paste:nil]; spin(0.8);
    NSString *pic = nil, *said = nil;
    for (NSString *n; (n = news());) { if ([n hasPrefix:@"image "]) pic = n; if ([n hasPrefix:@"wrote "]) said = n; }
    NSDictionary *pd = pic ? [NSJSONSerialization JSONObjectWithData:[[pic substringFromIndex:6] dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil] : nil;
    check(pd && [pd[@"mime"] isEqualToString:@"image/png"] && [said containsString:[@"cid:" stringByAppendingString:pd[@"cid"] ?: @"?"]] && ![said containsString:@"data:"], @"a pasted picture", said ?: @"(nothing)");
    // Files copied in the Finder are attached, and only macOS may name one.
    [NSPasteboard.generalPasteboard clearContents];
    [NSPasteboard.generalPasteboard writeObjects:@[[NSURL fileURLWithPath:@"/etc/hosts"]]];
    [web paste:nil];
    check([heard(@"file ") isEqualToString:@"file /etc/hosts"], @"a pasted file", @"was not attached");
    run(@"app('file /etc/passwd'); return 1");
    check(heard(@"file ") == nil, @"the page itself cannot name a file", @"it could");
    // A reply: caret on top, signature, then the original with its own look kept to itself.
    open_draft(nil);
    open_draft(@{ @"old": @"<html><head><style>p{color:#123456} div{font-size:40px}</style></head><body bgcolor='#eeeeee'><table><tr><td><p onclick='x()'>Dear all</p></td></tr></table><img src='cid:pic@x'><img src='https://t.example/o.gif' width=1 height=1><script>alert(1)</script></div></div></body></html>",
        @"lead": @"On Monday, Bob wrote:", @"cite": @YES, @"sign": @"<div>Ada <i>L</i></div>", @"inlines": @[@{ @"cid": @"pic@x", @"data": @"iVBORw0KGgo=" }] });
    NSString *first = html();
    check([first hasPrefix:@"<style>p{color:#123456} div{font-size:40px}</style><div><br></div>"] && [first containsString:@"<div class=\"gmail_signature\"><div>Ada <i>L</i></div></div>"] && [first containsString:@"On Monday, Bob wrote:"] && [first containsString:@"type=\"cite\""] && [first containsString:@"cid:pic@x"] && ![first containsString:@"o.gif"] && ![first containsString:@"alert"], @"a reply holds the signature and the original, cleaned", first);
    check([run(@"const d = pen.d, v = d.defaultView; return d.querySelector('.original p') && v.getComputedStyle(d.querySelector('.original p')).color === 'rgb(18, 52, 86)' && v.getComputedStyle(d.body.firstChild).fontSize === '14px'") boolValue], @"its styles stay off your words", @"they leaked");
    // Two locks, tried one at a time: what `clean` leaves, and what the frame's policy would stop anyway.
    check([run(@"return clean('<p onclick=\"x()\">a</p><svg onload=\"x()\"></svg><script>x()</script><a href=\"javascript:x()\">b</a>', []).documentElement.outerHTML.match(/onclick|onload|script>/) === null") boolValue], @"nothing that runs is let in", @"something was");
    run(@"window.hit = 0; const d = pen.d, b = d.createElement('div'); d.body.append(b); b.innerHTML = '<img src=\"data:,\" onerror=\"parent.hit = 1\"><a id=j href=\"javascript:parent.hit=2\">j</a><b id=c onclick=\"parent.hit = 3\">c</b>'; const s = d.createElement('script'); s.textContent = 'parent.hit = 4'; b.append(s); d.getElementById('c').click(); d.getElementById('j').click(); return 1"); spin(0.5);
    check([run(@"const n = window.hit; pen.d.body.lastChild.remove(); return n === 0") boolValue], @"and nothing would run if it were", @"it ran");
    [win makeFirstResponder:web]; run(@"typeHere(); return 1"); spin(0.2);
    type(@"Thanks", 0);
    has(@"typing lands above it", @[@"</style><div>Thanks</div><div><br></div><div class=\"gmail_signature\">"], @[]);
    run(@"report(); return 1");
    NSString *saved = html();
    open_draft(nil);
    open_draft(@{ @"html": saved, @"inlines": @[@{ @"cid": @"pic@x", @"data": @"iVBORw0KGgo=" }] });
    run(@"report(); return 1");
    is(@"a draft opens again exactly as it was", saved);
    open_draft(nil);
    open_draft(@{ @"old": @"<style>.b{background:#0a7;color:#fff}</style><table width=1400><tr><td><a class=b href='https://example.org/'>Shop</a></td></tr></table>", @"lead": @"x" });
    check([run(@"const d = pen.d, v = d.defaultView, o = d.querySelector('.original'); return v.getComputedStyle(d.querySelector('.b')).color === 'rgb(255, 255, 255)' && o.scrollWidth <= o.clientWidth + 1 && d.documentElement.scrollWidth <= v.innerWidth") boolValue], @"a wide design fits, and its buttons keep their colours", run(@"const o = pen.d.querySelector('.original'); return o.scrollWidth + ' in ' + o.clientWidth"));
    // Changing who it is from swaps the signature and nothing else.
    open_draft(nil); open_draft(@{ @"sign": @"<div>Ada at home</div>" });
    [win makeFirstResponder:web]; run(@"typeHere(); return 1"); spin(0.2); type(@"Hello", 0); html();
    open_draft(@{ @"sign": @"<div>Ada at work</div>" });
    has(@"another sender, another signature", @[@"<div>Hello</div>", @"Ada at work"], @[@"at home"]);
    open_draft(@{ @"sign": @"" });
    has(@"or none", @[@"<div>Hello</div>"], @[@"gmail_signature"]);
    // A draft from another device is a whole page. Opening and closing it is no change; writing or another signature is.
    NSDictionary *there = @{ @"html": @"<!doctype html><html><head><style>p{margin:0}</style><script>alert(1)</script></head><body><div dir='ltr'>From the phone</div></body></html>" };
    open_draft(nil); open_draft(there);
    check(heard(@"wrote ") == nil, @"a draft from elsewhere opens as it is", @"it was reported as written");
    run(@"ask('close'); return 1");
    has(@"closing it says what is there", @[@"<div dir=\"ltr\">From the phone</div>"], @[@"<body", @"alert"]);
    run(@"ask('close'); return 1");
    check([heard(@"wrote ") containsString:@"\"touched\":false"], @"and that nobody changed it", @"it says it was changed");
    NSMutableDictionary *signedThere = [there mutableCopy]; signedThere[@"sign"] = @"<div>Ada at work</div>";
    open_draft(signedThere);
    check([heard(@"wrote ") containsString:@"\"touched\":true"], @"another signature is a change", @"it says nothing changed");
    // Keys that belong to the app.
    [win makeFirstResponder:web]; run(@"typeHere(); return 1"); spin(0.2); while (news()) {}
    type(@"\r", NSEventModifierFlagCommand);
    check(heard(@"send") != nil, @"Command-Return sends", @"nothing was sent");
    type(@"\x1b", 0);
    check(heard(@"close") != nil, @"Escape puts it away", @"nothing happened");
    open_draft(nil);
    check([run(@"return !document.body.classList.contains('writing') && desk.hidden") boolValue], @"and the message below comes back", @"it did not");
    check([[NSUserDefaults.standardUserDefaults objectForKey:@"WebContinuousSpellCheckingEnabled"] boolValue], @"spelling is checked as you type", @"it is off");
    [NSPasteboard.generalPasteboard clearContents];
    if (kept.count) [NSPasteboard.generalPasteboard writeObjects:kept];
}

int main(void) { @autoreleasepool {
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
    int fds[2]; socketpair(AF_UNIX, SOCK_STREAM, 0, fds);
    win = [[ActiveWindow alloc] initWithContentRect:NSMakeRect(-6000, -6000, 1000, 700) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
    [win.contentView addSubview:[[UiMetalView alloc] initWithFrame:win.contentView.bounds]];
    [win orderFrontRegardless];
    bloodmail_mac_start(fds[0]);
    bloodmail_mac_place(400, 52, 600, 648, 1);
    // The sign-in picture decodes: its corner is clear and the drop on its seal is red.
    static uint8_t px[212 * 182 * 4]; const uint8_t *seal = px + (75 * 212 + 106) * 4;
    check(bloodmail_mac_letter(px, sizeof px) == sizeof px && px[3] == 0 && seal[3] == 255 && seal[0] > 150 && seal[1] < 90, @"the sign-in letter is there", @"missing");
    // The menus: ours go between those the toolkit makes, show their keys, and leave the keys to the app.
    NSMenu *bar = [NSMenu new];
    for (NSString *n in @[@"", @"Edit", @"View", @"Window"]) { NSMenuItem *i = [NSMenuItem new]; i.submenu = [[NSMenu alloc] initWithTitle:n]; [bar addItem:i]; }
    [bar.itemArray[2].submenu addItemWithTitle:@"Enter Full Screen" action:@selector(toggleFullScreen:) keyEquivalent:@"f"];
    NSApp.mainMenu = bar;
    while (news()) {}
    for (NSString *ticked in @[@"1", @"2"]) {
        NSString *lines = [NSString stringWithFormat:@"File\tNew Message\tdo compose\tcmd n\t1\nView\tCompact List\tmenu compact\t\t%@\nMailbox\tInbox\tgo Inbox\t\t2\nMailbox\nMailbox\tSearch\tdo search\t/\t1\nMessage\tReply\tdo reply\tr\t0\nMessage\tPrint\tdo print\tcmd shift f5\t1", ticked];
        bloodmail_mac_menus((const uint8_t *)lines.UTF8String, strlen(lines.UTF8String));
    }
    NSMutableArray *names = [NSMutableArray array];
    for (NSMenuItem *i in bar.itemArray) [names addObject:i.submenu.title];
    NSMenu *view = bar.itemArray[3].submenu, *box = bar.itemArray[4].submenu, *letter = bar.itemArray[5].submenu;
    check([[names componentsJoinedByString:@" "] isEqualToString:@" File Edit View Mailbox Message Window"], @"the menus are in their usual order", [names componentsJoinedByString:@" "]);
    check(view.numberOfItems == 3 && view.itemArray[0].state == NSControlStateValueOn && [view.itemArray[2].title isEqualToString:@"Enter Full Screen"] && box.numberOfItems == 3 && box.itemArray[1].isSeparatorItem, @"filling them again replaces only our lines", view.description);
    check(!letter.itemArray[0].enabled && letter.itemArray[1].enabled && letter.itemArray[1].keyEquivalentModifierMask == (NSEventModifierFlagCommand | NSEventModifierFlagShift) && [letter.itemArray[1].keyEquivalent characterAtIndex:0] == NSF5FunctionKey, @"they show the right keys, and what cannot be done now", letter.description);
    NSEvent *(^stroke)(NSString *, NSEventModifierFlags) = ^(NSString *c, NSEventModifierFlags f) { return [NSEvent keyEventWithType:NSEventTypeKeyDown location:NSZeroPoint modifierFlags:f timestamp:0 windowNumber:win.windowNumber context:nil characters:c charactersIgnoringModifiers:c isARepeat:NO keyCode:0]; };
    BOOL took = NO;
    for (NSMenuItem *i in bar.itemArray) took |= [i.submenu performKeyEquivalent:stroke(@"n", NSEventModifierFlagCommand)] || [i.submenu performKeyEquivalent:stroke(@"/", 0)];
    // Nor when macOS itself looks through the whole menu bar.
    took |= [bar performKeyEquivalent:stroke(@"n", NSEventModifierFlagCommand)] || [bar performKeyEquivalent:stroke(@"/", 0)];
    [NSApp sendEvent:stroke(@"n", NSEventModifierFlagCommand)];
    check(!took && !news(), @"a key is never taken by a menu", @"taken");
    [box performActionForItemAtIndex:2];
    NSString *said = news();
    check([said isEqualToString:@"do search"], @"choosing a line tells the app", said);
    for (NSView *v in win.contentView.subviews) if ([v isKindOfClass:WKWebView.class]) web = (WKWebView *)v;
    NSString *html = @"<table width=700><tr><td><p><a href='https://example.org/a?x=1&amp;reg=2'>Designed link</a></p>"
        "<p><a href='https://example.org/same' target='_self'>Same frame</a> <a href='http://example.org/top' target='_top'>Top frame</a></p>"
        "<p><a href='https://example.org/picture'><b style='display:block;width:120px;height:40px;background:#ccc'>Boxed</b></a></p>"
        "<p><a href='mailto:ada@example.org?subject=Hi'>Write</a> <a href='www.example.org/bare'>No scheme</a></p>"
        "<p><a href='https://example.org/button' style='background:#06c;color:#fff;text-decoration:none;padding:8px'>Button</a></p>"
        "<p>Join at https://example.org/meet/abc?pwd=1&amp;x=2. Or (see www.example.net/help), write to bob.m@example.org, or try example.com/start</p></td></tr></table>";
    NSDictionary *(^item)(int, NSString *, NSString *) = ^(int i, NSString *h, NSString *t) { return @{ @"id": @(i), @"from": @"A", @"addr": @"a", @"route": @"a", @"when": @"1", @"preview": @"", @"unread": @NO, @"open": @YES, @"state": @1, @"html": h, @"text": t, @"files": @[@{ @"name": @"plan.pdf", @"size": @"1 KB" }], @"pictures": @YES, @"inlines": @[] }; };
    NSData *json = [NSJSONSerialization dataWithJSONObject:@{ @"key": @"t", @"subject": @"Links", @"dark": @YES, @"accent": @"#e0404c", @"link": @"#a8141f", @"items": @[item(1, html, @""), item(2, @"<div>See <a href='https://example.org/simple'>the plan</a> or https://example.org/typed</div>", @""), item(3, @"", @"Look at https://example.org/plain, now. Version 2.0 costs 3.50")] } options:0 error:nil];
    bloodmail_mac_show(json.bytes, json.length);
    spin(2);
    if (getenv("TRACE")) run(@"window.seen = []; addEventListener('mousedown', e => seen.push(e.target.tagName + ' ' + e.clientX + ',' + e.clientY), true)");
    expect(@"Designed link", @"open https://example.org/a?x=1&reg=2");
    expect(@"Same frame", @"open https://example.org/same");
    expect(@"Top frame", @"open http://example.org/top");
    expect(@"Boxed", @"open https://example.org/picture");
    expect(@"Write", @"open mailto:ada@example.org?subject=Hi");
    expect(@"the plan", @"open https://example.org/simple");
    expect(@"https://example.org/plain", @"open https://example.org/plain");
    expect(@"No scheme", @"open https://www.example.org/bare");
    expect(@"Button", @"open https://example.org/button");
    expect(@"https://example.org/meet/abc?pwd=1&x=2", @"open https://example.org/meet/abc?pwd=1&x=2");
    expect(@"www.example.net/help", @"open https://www.example.net/help");
    expect(@"bob.m@example.org", @"open mailto:bob.m@example.org");
    expect(@"example.com/start", @"open https://example.com/start");
    expect(@"https://example.org/typed", @"open https://example.org/typed");
    // The page can never pretend to be a menu, the Dock or the Mac.
    for (NSString *s in @[@"do trash", @"go Bin", @"menu readall", @"dock compose", @"mac 1111", @"file /etc/passwd"]) run([NSString stringWithFormat:@"webkit.messageHandlers.app.postMessage('%@'); return 1", s]);
    spin(0.3);
    NSString *sly = news();
    check(!sly, @"the page cannot speak for a menu", sly);
    // Red and underlined, except where the sender drew a button. Numbers are not addresses.
    NSString *look = run(@"const out = []; for (const f of [null, ...document.querySelectorAll('iframe')]) { const d = f ? f.contentDocument : document, w = f ? f.contentWindow : window;"
        " for (const a of d.querySelectorAll('a')) { const s = w.getComputedStyle(a), c = s.color.match(/\\d+/g).map(Number); out.push((c[0] > 150 && c[1] < 90 && s.textDecorationLine === 'underline' ? 'link' : 'plain') + (a.textContent === 'Button' ? '!' : '')) } } return [...new Set(out)].sort().join(' ')");
    if (![look isEqualToString:@"link plain!"]) { failed++; printf("  FAIL looks: %s\n", look.UTF8String); } else printf("  ok   links are red and underlined, buttons keep their design\n");
    if (getenv("TRACE")) NSLog(@"%@", run(@"return seen.join(' | ')"));
    // Finding reaches every message in either direction, across tags and line breaks, and wraps.
    [win makeFirstResponder:web];
    run(@"openFind(); return 1");
    for (NSArray *t in @[@[@"costs", @"1 of 1|costs"], @[@"designed", @"1 of 1|Designed"], @[@"the  plan", @"1 of 1|the plan"], @[@"see the plan or", @"1 of 1|See the plan or"], @[@"example.org", @"1 of 4|example.org"], @[@"<", @"4 of 4|example.org"], @[@">", @"1 of 4|example.org"], @[@".*", @"None|"], @[@"zebra", @"None|"], @[@"", @"|"]]) {
        NSString *w = t[0];
        if ([w isEqualToString:@"<"]) run(@"step(-1); return 1"); else if ([w isEqualToString:@">"]) run(@"step(1); return 1");
        else run([NSString stringWithFormat:@"words.value = '%@'; words.oninput(); return 1", w]);
        NSString *hit = run(@"return count.textContent + '|' + (hits[at] || '')");
        BOOL ok = [hit hasPrefix:t[1]];
        if (!ok) failed++;
        printf("  %s find %s -> %s\n", ok ? "ok  " : "FAIL", w.UTF8String, hit.UTF8String);
    }
    run(@"closeFind(); return 1");
    expect(@"plan.pdf1 KB", @"look 0 0");
    expect(@"\u2193", @"save 0 0");
    NSString *left = run(@"return main.querySelectorAll('iframe').length + ' ' + location.href");
    if (![left hasPrefix:@"2 https://reader.invalid/"]) { failed++; printf("  FAIL the page moved: %s\n", left.UTF8String); }
    // Old replies fold away; what someone forwards does not.
    for (NSArray *t in @[@[@"Hi<div class=gmail_quote><div class=gmail_attr>On Monday Bob wrote:</div><blockquote>old</blockquote></div>", @"folded"], @[@"Hi<div class=gmail_quote><div class=gmail_attr>---------- Message transféré ----------<br>De : Bob</div><table><tr><td>new to you</td></tr></table></div>", @"open"],
        @[@"<div>FYI</div><div>Begin forwarded message:</div><blockquote type=cite>new to you</blockquote>", @"open"]]) {
        json = [NSJSONSerialization dataWithJSONObject:@{ @"key": t[0], @"subject": @"Fold", @"dark": @YES, @"accent": @"#e0404c", @"link": @"#a8141f", @"zoom": @100, @"items": @[item(20, t[0], @"")] } options:0 error:nil];
        bloodmail_mac_show(json.bytes, json.length); spin(0.3);
        NSString *now = run(@"return main.querySelector('iframe').contentDocument.getElementById('hide-old') ? 'folded' : 'open'");
        if (![now isEqualToString:t[1]]) failed++;
        printf("  %s %s\n", [now isEqualToString:t[1]] ? "ok  " : "FAIL", [[t[1] stringByAppendingString:@": "] stringByAppendingString:[t[0] substringToIndex:28]].UTF8String);
    }
    // Bigger text reaches messages already open and ones opened later, wraps at the edge, and can still be clicked.
    NSString *(^size)(void) = ^{ return run(@"return [...main.querySelectorAll('iframe')].map(f => { const r = f.getBoundingClientRect(); return (r.width / f.offsetWidth).toFixed(2) + ' ' + Math.round(r.width - f.parentNode.clientWidth) }).join(', ') + ' | ' + [...document.querySelectorAll('.text')].map(t => parseFloat(getComputedStyle(t).fontSize).toFixed(1))"); };
    NSArray *plain = @[item(8, @"<div>See <a href='https://example.org/later'>opened later</a> words</div>", @""), item(9, @"", @"Plain words")];
    NSArray *steps = @[
        @[@"t", @100, @[item(2, @"<div>See <a href='https://example.org/simple'>the plan</a> or https://example.org/typed</div>", @"")], @"1.00 0 | "],
        @[@"t", @120, @[item(2, @"<div>See <a href='https://example.org/simple'>the plan</a> or https://example.org/typed</div>", @"")], @"1.20 0 | "],
        @[@"z", @120, plain, @"1.20 0 | 16.8"],
        @[@"z", @80, plain, @"0.80 0 | 11.2"],
        @[@"z", @100, plain, @"1.00 0 | 14.0"],
        @[@"z", @130, plain, @"1.30 0 | 18.2"],
    ];
    for (NSArray *t in steps) {
        json = [NSJSONSerialization dataWithJSONObject:@{ @"key": t[0], @"subject": @"Size", @"dark": @YES, @"accent": @"#e0404c", @"link": @"#a8141f", @"zoom": t[1], @"items": t[2] } options:0 error:nil];
        bloodmail_mac_show(json.bytes, json.length);
        NSString *now = nil; // A window nobody can see is redrawn late.
        for (int i = 0; i < 12 && ![(now = size()) isEqualToString:t[3]]; i++) spin(0.3);
        BOOL ok = [now isEqualToString:t[3]];
        if (!ok) failed++;
        printf("  %s size %s -> %s\n", ok ? "ok  " : "FAIL", [[t[1] stringValue] UTF8String], now.UTF8String);
    }
    expect(@"opened later", @"open https://example.org/later");
    writing();
    printf(failed ? "%d failed\n" : "links and writing work\n", failed);
    return failed != 0;
} }
