// Connects to real mail servers without signing in, and checks that bad certificates are refused.
#import <Foundation/Foundation.h>
#include <poll.h>
#include "../../mac/net.m"
static int failed = 0;
static void note(BOOL ok, NSString *s) { if (!ok) failed++; printf("  %s %s\n", ok ? "ok  " : "FAIL", s.UTF8String); }

// Reads what the server says to `ask` once the greeting is out of the way.
static NSString *talk(int fd, const char *ask, NSString *until) {
    NSMutableString *all = [NSMutableString string];
    char b[4096];
    BOOL asked = NO;
    for (struct pollfd p = { fd, POLLIN, 0 }; poll(&p, 1, 15000) > 0;) {
        ssize_t n = read(fd, b, sizeof b);
        if (n <= 0) break;
        [all appendString:[[NSString alloc] initWithBytes:b length:(NSUInteger)n encoding:NSISOLatin1StringEncoding]];
        if (!asked) { asked = YES; [all setString:@""]; write(fd, ask, strlen(ask)); }
        else if ([all containsString:until]) return all;
    }
    return nil;
}

static void server(const char *host, uint32_t port, int start) {
    int why = 0, fd = bloodmail_net_dial((const uint8_t *)host, strlen(host), port, start, &why);
    BOOL imap = port == 993 || port == 143;
    NSString *said = fd < 0 ? nil : imap ? talk(fd, "a CAPABILITY\r\n", @"a OK") : talk(fd, "EHLO [127.0.0.1]\r\n", @"250 ");
    note([said rangeOfString:@"AUTH" options:NSCaseInsensitiveSearch].length > 0 || [said containsString:@"LOGIN"], [NSString stringWithFormat:@"%s:%u%s offers sign-in%@", host, port, start ? " (starttls)" : "", fd < 0 ? [NSString stringWithFormat:@", no connection, why %d", why] : @""]);
    if (fd >= 0) close(fd);
}

static void web(const char *url, const char *form, BOOL want) {
    static uint8_t out[262144]; uint64_t n = 0;
    int st = bloodmail_net_fetch((const uint8_t *)url, strlen(url), (const uint8_t *)form, strlen(form), 9000, out, sizeof out, &n);
    note((st >= 200 && st < 500) == want, [NSString stringWithFormat:@"%s %s -> %d, %llu bytes", want ? "answers" : "refused", url, st, n]);
}

// One account that is slow to read its mail must not hold up another.
static void crowd(void) {
    BloodmailPipe *p = [BloodmailPipe new];
    p.seen = [NSMutableData data];
    p.task = [session() streamTaskWithHostName:@"speed.cloudflare.com" port:443];
    [p.task startSecureConnection];
    [p.task resume];
    int ends[2], yes = 1;
    socketpair(AF_UNIX, SOCK_STREAM, 0, ends);
    for (int i = 0; i < 2; i++) setsockopt(ends[i], SOL_SOCKET, SO_NOSIGPIPE, &yes, sizeof yes);
    p.fd = ends[0];
    [NSThread detachNewThreadWithBlock:^{ [p drain]; }];
    [NSThread detachNewThreadWithBlock:^{ [p pour]; }];
    dprintf(ends[1], "GET /__down?bytes=20000000 HTTP/1.1\r\nHost: speed.cloudflare.com\r\nConnection: close\r\n\r\n");
    [NSThread sleepForTimeInterval:2]; // Nothing reads it, so it backs up.
    __block int fd = -1;
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    [NSThread detachNewThreadWithBlock:^{ int w = 0; fd = bloodmail_net_dial((const uint8_t *)"imap.gmail.com", 14, 993, 0, &w); dispatch_semaphore_signal(done); }];
    BOOL intime = !dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, 8 * NSEC_PER_SEC));
    note(intime && fd >= 0, @"a slow account does not hold up another");
    size_t got = 0;
    char b[65536];
    for (ssize_t n; (n = read(ends[1], b, sizeof b)) > 0;) got += (size_t)n;
    note(got > 20000000, [NSString stringWithFormat:@"and still gets all of its own mail (%zu bytes)", got]);
    close(ends[1]);
}

int main(void) { @autoreleasepool {
    crowd();
    server("imap.gmail.com", 993, 0); server("smtp.gmail.com", 465, 0); server("smtp.gmail.com", 587, 2);
    server("imap.mail.me.com", 993, 0); server("smtp.mail.me.com", 587, 2);
    server("outlook.office365.com", 993, 0); server("smtp.office365.com", 587, 2); server("smtp-mail.outlook.com", 587, 2);
    server("imap.mail.yahoo.com", 993, 0); server("smtp.mail.yahoo.com", 465, 0); server("imap.fastmail.com", 993, 0); server("imap.gmx.net", 143, 1);
    web("https://example.com/", "", YES);
    for (NSString *h in @[@"expired", @"self-signed", @"wrong.host", @"untrusted-root"]) web([NSString stringWithFormat:@"https://%@.badssl.com/", h].UTF8String, "", NO);
    web("http://badssl.com/", "", NO); web("https://oauth2.googleapis.com/token", "grant_type=x", YES); web("https://nowhere.invalid/", "", NO);
    static uint8_t mx[65536]; uint64_t got = 0; const char *ask = "https://cloudflare-dns.com/dns-query?name=google.com&type=MX";
    bloodmail_net_fetch((const uint8_t *)ask, strlen(ask), (const uint8_t *)"", 0, 9000, mx, sizeof mx, &got);
    note([[[NSString alloc] initWithBytes:mx length:got encoding:NSUTF8StringEncoding] containsString:@"smtp.google.com"], @"a company's mail records can be looked up");
    int why = 0; const char *no = "nowhere.invalid";
    note(bloodmail_net_dial((const uint8_t *)no, strlen(no), 993, 0, &why) == -1 && why == 1, @"an unknown server is unreachable");
    // Opening and dropping many must not leak sockets.
    int before = dup(0); close(before);
    for (int i = 0; i < 8; i++) { int fd = bloodmail_net_dial((const uint8_t *)"imap.gmail.com", 14, 993, 0, &why); if (fd >= 0) close(fd); }
    [NSThread sleepForTimeInterval:3];
    int after = dup(0); close(after);
    note(after - before <= 4, [NSString stringWithFormat:@"closed connections are given back (%d, then %d)", before, after]);
    printf(failed ? "%d failed\n" : "all connections behave\n", failed);
    return failed != 0;
} }
