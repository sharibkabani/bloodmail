// Encrypted connections and web requests, made by macOS: its TLS, its certificates, its proxies.
// Any thread may call these.
#import <Foundation/Foundation.h>
#include <sys/socket.h>
#include <unistd.h>

enum { UNREACHABLE = 1, UNTRUSTED = 2, REFUSED = 3, DROPPED = 4 };

static NSURLSession *session(void) {
    static NSURLSession *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSURLSessionConfiguration *c = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        // Mail connections stay open for days, mostly silent.
        c.timeoutIntervalForRequest = c.timeoutIntervalForResource = 365 * 86400.0;
        s = [NSURLSession sessionWithConfiguration:c];
    });
    return s;
}

static NSString *text(const uint8_t *p, uint64_t n) { return [[NSString alloc] initWithBytes:p length:n encoding:NSUTF8StringEncoding] ?: @""; }

// ---- mail connections

// Joins a connection to a socket the app reads and writes. Closes its end when the last user lets go.
@interface BloodmailPipe : NSObject
@property NSURLSessionStreamTask *task;
@property NSMutableData *seen;
@property int fd;
@property int why;
@end
@implementation BloodmailPipe
- (void)dealloc { [_task cancel]; if (_fd >= 0) close(_fd); }

- (void)fail:(NSError *)e {
    BOOL tls = [e.domain isEqualToString:NSOSStatusErrorDomain];
    // Certificate faults (Security/SecureTransport.h). macOS reports some as a plain hang-up.
    self.why = tls && (e.code == -9807 || e.code == -9808 || (e.code <= -9812 && e.code >= -9815) || e.code == -9843) ? UNTRUSTED : tls ? DROPPED : e ? UNREACHABLE : DROPPED;
}

// Waits for more bytes, for good if `limit` is 0.
- (BOOL)more:(NSTimeInterval)limit {
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    __block NSData *got = nil;
    __block NSError *err = nil;
    [self.task readDataOfMinLength:1 maxLength:65536 timeout:limit completionHandler:^(NSData *d, BOOL end, NSError *e) { got = d; err = e; dispatch_semaphore_signal(done); }];
    dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
    if (got.length == 0) { [self fail:err]; return NO; }
    [self.seen appendData:got];
    return YES;
}

- (NSString *)line {
    for (;;) {
        NSRange end = [self.seen rangeOfData:[NSData dataWithBytes:"\n" length:1] options:0 range:NSMakeRange(0, self.seen.length)];
        if (end.location != NSNotFound) {
            NSString *s = text(self.seen.bytes, end.location);
            [self.seen replaceBytesInRange:NSMakeRange(0, end.location + 1) withBytes:NULL length:0];
            return s;
        }
        if (self.seen.length > 65536 || ![self more:15]) return nil;
    }
}

// Sends a line and reads the answer: the first line starting with `tag` that is not continued.
- (BOOL)ask:(NSString *)line tag:(NSString *)tag want:(NSString *)want {
    if (line) [self.task writeData:[[line stringByAppendingString:@"\r\n"] dataUsingEncoding:NSUTF8StringEncoding] timeout:15 completionHandler:^(NSError *e) {}];
    for (NSString *s; (s = [self line]);) {
        if ((tag.length && ![s hasPrefix:tag]) || (s.length > 3 && !tag.length && [s characterAtIndex:3] == '-')) continue;
        if ([s hasPrefix:want]) return YES;
        self.why = REFUSED;
        return NO;
    }
    return NO;
}

- (BOOL)begin:(int)start {
    if (start == 0) {
        [self.task startSecureConnection];
        [self.task resume];
        return [self more:15]; // The server speaks first, which also proves the certificate was accepted.
    }
    [self.task resume];
    BOOL imap = start == 1;
    BOOL agreed = imap ? [self ask:nil tag:@"* " want:@"* OK"] && [self ask:@"s STARTTLS" tag:@"s " want:@"s OK"]
        : [self ask:nil tag:@"" want:@"220"] && [self ask:@"EHLO [127.0.0.1]" tag:@"" want:@"250"] && [self ask:@"STARTTLS" tag:@"" want:@"220"];
    if (!agreed) return NO;
    // Whatever else arrived in the clear could be anyone's, so none of it is kept.
    self.seen.length = 0;
    [self.task startSecureConnection];
    if (!(imap ? [self ask:@"t NOOP" tag:@"t " want:@"t OK"] : [self ask:@"EHLO [127.0.0.1]" tag:@"" want:@"250"])) return NO;
    // The app expects a greeting, as on a connection that was secure from the start.
    [self.seen setData:[imap ? @"* OK ready\r\n" : @"220 ready\r\n" dataUsingEncoding:NSUTF8StringEncoding]];
    return YES;
}

// Hands the app what arrives. Runs on a thread of its own: the session has one queue for every
// connection, so writing from there would let one slow account hold up the rest.
- (void)pour {
    for (BOOL on = YES; on;) @autoreleasepool {
        const uint8_t *p = self.seen.bytes;
        for (size_t left = self.seen.length; on && left > 0;) { ssize_t n = write(self.fd, p, left); on = n > 0; if (on) { p += n; left -= (size_t)n; } }
        self.seen.length = 0;
        on = on && [self more:0];
    }
    shutdown(self.fd, SHUT_RDWR);
    [self.task cancel];
}

- (void)drain {
    uint8_t buf[16384];
    for (ssize_t n; (n = read(self.fd, buf, sizeof buf)) > 0;) @autoreleasepool {
        dispatch_semaphore_t done = dispatch_semaphore_create(0);
        __block BOOL ok = NO;
        [self.task writeData:[NSData dataWithBytes:buf length:(NSUInteger)n] timeout:60 completionHandler:^(NSError *e) { ok = e == nil; dispatch_semaphore_signal(done); }];
        dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
        if (!ok) break;
    }
    shutdown(self.fd, SHUT_RDWR);
    [self.task cancel];
}
@end

// Opens a secure connection and returns a socket to it, or -1 with the reason in `why`.
// `start`: 0 secure from the first byte, 1 IMAP STARTTLS, 2 SMTP STARTTLS.
int32_t bloodmail_net_dial(const uint8_t *host, uint64_t len, uint32_t port, int32_t start, int32_t *why) {
    @autoreleasepool {
        BloodmailPipe *p = [BloodmailPipe new];
        p.fd = -1;
        p.seen = [NSMutableData data];
        p.task = [session() streamTaskWithHostName:text(host, len) port:port];
        int ends[2], yes = 1;
        if (![p begin:start] || socketpair(AF_UNIX, SOCK_STREAM, 0, ends) != 0) { *why = p.why ?: DROPPED; return -1; }
        for (int i = 0; i < 2; i++) setsockopt(ends[i], SOL_SOCKET, SO_NOSIGPIPE, &yes, sizeof yes);
        p.fd = ends[0];
        [NSThread detachNewThreadWithBlock:^{ [p drain]; }];
        [NSThread detachNewThreadWithBlock:^{ [p pour]; }];
        return ends[1];
    }
}

// ---- web requests

@interface BloodmailAsk : NSObject <NSURLSessionDataDelegate>
@property NSMutableData *body;
@property NSUInteger cap;
@property NSInteger status;
@property dispatch_semaphore_t done;
@end
@implementation BloodmailAsk
- (void)URLSession:(NSURLSession *)s dataTask:(NSURLSessionDataTask *)t didReceiveData:(NSData *)d {
    if (self.body.length + d.length > self.cap) { self.status = 0; [t cancel]; return; }
    [self.body appendData:d];
}
- (void)URLSession:(NSURLSession *)s dataTask:(NSURLSessionDataTask *)t didReceiveResponse:(NSURLResponse *)r completionHandler:(void (^)(NSURLSessionResponseDisposition))go {
    self.status = ((NSHTTPURLResponse *)r).statusCode;
    go(NSURLSessionResponseAllow);
}
// A redirect must not lead somewhere unencrypted.
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionTask *)t willPerformHTTPRedirection:(NSHTTPURLResponse *)r newRequest:(NSURLRequest *)q completionHandler:(void (^)(NSURLRequest *))go {
    go([q.URL.scheme.lowercaseString isEqualToString:@"https"] ? q : nil);
}
- (void)URLSession:(NSURLSession *)s task:(NSURLSessionTask *)t didCompleteWithError:(NSError *)e {
    if (e) self.status = 0;
    dispatch_semaphore_signal(self.done);
}
@end

// Fetches an https address, or posts `form` to it when there is one. Returns the HTTP status, or 0.
int32_t bloodmail_net_fetch(const uint8_t *url, uint64_t url_len, const uint8_t *form, uint64_t form_len, uint32_t ms, uint8_t *out, uint64_t cap, uint64_t *n) {
    @autoreleasepool {
        *n = 0;
        NSURL *u = [NSURL URLWithString:text(url, url_len)];
        if (![u.scheme.lowercaseString isEqualToString:@"https"]) return 0;
        NSMutableURLRequest *q = [NSMutableURLRequest requestWithURL:u cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:ms / 1000.0];
        // Mail records only come as JSON when asked for in exactly this way.
        if ([u.path isEqualToString:@"/dns-query"]) [q setValue:@"application/dns-json" forHTTPHeaderField:@"Accept"];
        [q setValue:@"Bloodmail" forHTTPHeaderField:@"User-Agent"];
        if (form_len) { q.HTTPMethod = @"POST"; q.HTTPBody = [NSData dataWithBytes:form length:form_len]; [q setValue:@"application/x-www-form-urlencoded" forHTTPHeaderField:@"Content-Type"]; }
        BloodmailAsk *a = [BloodmailAsk new];
        a.body = [NSMutableData data];
        a.cap = cap;
        a.done = dispatch_semaphore_create(0);
        NSURLSessionDataTask *t = [session() dataTaskWithRequest:q];
        t.delegate = a;
        [t resume];
        if (dispatch_semaphore_wait(a.done, dispatch_time(DISPATCH_TIME_NOW, (int64_t)ms * 1000000))) { [t cancel]; return 0; }
        memcpy(out, a.body.bytes, a.body.length);
        *n = a.body.length;
        return (int32_t)a.status;
    }
}
