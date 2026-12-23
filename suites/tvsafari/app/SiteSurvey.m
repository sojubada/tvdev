// 시험용. CI 사본의 main.m 끝에만 붙는다(앱 저장소에는 넣지 않는다).
// 사이트마다 앱 자신의 경로로 주소 열기 → 링 아래(화면 단위) 스크롤 → 포인터 클릭 → 뒤로를 하고 한 줄씩 기록한다.
#import <ImageIO/ImageIO.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import "ViewController.h"
#import "BrowserWebView.h"
#import "BrowserDiagnosticsLog.h"
#import "BrowserRemoteInputController.h"
#import "BrowserTabCoordinator.h"
#import "BrowserViewModel.h"
#import "BrowserPagePopups.h"

@interface ViewController (Survey) <BrowserRemoteInputControllerHost>
- (void)openAddressOrSearch:(NSString *)text;
- (void)browserShowTopNav;
@end
@interface BrowserRemoteInputController (Survey)
- (void)startDpadPageScrollWithDeltaY:(CGFloat)deltaY;
@end

typedef void (^SVBlock)(void);
typedef void (^SVJSON)(NSDictionary *_Nullable);

@interface SiteSurvey : NSObject
@property (nonatomic, weak) ViewController *vc;
@property (nonatomic, copy) NSString *dir;
@property (nonatomic, copy) NSArray<NSDictionary *> *sites;
@property (nonatomic) NSUInteger index;
@property (nonatomic) NSMutableDictionary *row;
@property (nonatomic) CFTimeInterval t0, lastFrame, maxGap, stall;
@property (nonatomic) CADisplayLink *link;
@property (nonatomic) NSInteger status;
@property (nonatomic, copy) NSString *mime;
@property (nonatomic, weak) UIViewController *handled;
@property (nonatomic) BOOL shooting;
@property (nonatomic) NSInteger committed;
@end

static SiteSurvey *gSurvey;

@implementation SiteSurvey

+ (void)load {
    if (getenv("SURVEY") == NULL) { return; }
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:nil usingBlock:^(__unused NSNotification *n) {
        if (gSurvey != nil) { return; }
        gSurvey = [SiteSurvey new];
        [gSurvey after:4.0 run:^{ [gSurvey start]; }];
    }];
}

#pragma mark 도구

- (void)after:(NSTimeInterval)s run:(SVBlock)block {
    NSTimer *t = [NSTimer timerWithTimeInterval:s repeats:NO block:^(__unused NSTimer *x) { block(); }];
    [NSRunLoop.mainRunLoop addTimer:t forMode:NSRunLoopCommonModes];
}

- (void)poll:(NSTimeInterval)every limit:(NSTimeInterval)limit until:(BOOL (^)(void))ok then:(void (^)(BOOL met))then {
    CFTimeInterval end = CACurrentMediaTime() + limit;
    __block BOOL finished = NO;
    NSTimer *t = [NSTimer timerWithTimeInterval:every repeats:YES block:^(NSTimer *x) {
        if (finished) { return; }
        [self handlePresented];
        BOOL met = ok();
        if (finished) { return; }
        if (met || CACurrentMediaTime() > end) { finished = YES; [x invalidate]; then(met); }
    }];
    [NSRunLoop.mainRunLoop addTimer:t forMode:NSRunLoopCommonModes];
}

- (void)js:(NSString *)script then:(SVJSON)then {
    __block BOOL finished = NO;
    [self after:6.0 run:^{ if (!finished) { finished = YES; self.row[@"jsTimeouts"] = @([self.row[@"jsTimeouts"] integerValue] + 1); then(nil); } }];
    BrowserWebView *web = self.web;
    if (web == nil) { finished = YES; then(nil); return; }
    [web evaluateJavaScript:script completion:^(NSString *result, NSError *error) {
        if (finished) { return; }
        finished = YES;
        id o = result.length > 0 ? [NSJSONSerialization JSONObjectWithData:[result dataUsingEncoding:NSUTF8StringEncoding] options:0 error:NULL] : nil;
        if (o == nil && error != nil) { self.row[@"jsError"] = error.localizedDescription ?: @"?"; }
        then([o isKindOfClass:NSDictionary.class] ? o : nil);
    }];
}

- (BrowserWebView *)web { return ((BrowserTabCoordinator *)[self.vc valueForKey:@"tabCoordinator"]).activeWebView; }
- (BrowserTabCoordinator *)tabs { return [self.vc valueForKey:@"tabCoordinator"]; }
- (BrowserViewModel *)model { return [self.vc valueForKey:@"viewModel"]; }
- (BrowserRemoteInputController *)remote { return [self.vc valueForKey:@"remoteInputController"]; }
- (NSString *)file:(NSString *)n { return [self.dir stringByAppendingPathComponent:n]; }
- (NSString *)source:(NSString *)n { return [NSString stringWithContentsOfFile:[self file:n] encoding:NSUTF8StringEncoding error:NULL] ?: @""; }
- (NSNumber *)since { return @(round((CACurrentMediaTime() - self.t0) * 100) / 100); }

- (void)phase:(NSString *)p {
    [[NSString stringWithFormat:@"%lu %@", (unsigned long)self.index, p] writeToFile:[self file:@"state"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
}

- (void)event:(NSString *)kind info:(NSDictionary *)info {
    NSMutableDictionary *e = [info mutableCopy]; e[@"kind"] = kind; e[@"t"] = self.since;
    NSMutableArray *a = self.row[@"events"]; if (a.count < 30) { [a addObject:e]; }
}

// 화면은 맥 쪽에서 찍는다(simctl). 요청 파일을 두고 응답 파일을 기다린다.
- (void)shot:(NSString *)name then:(SVBlock)then {
    NSString *ack = [self file:@"shot.ack"];
    [NSFileManager.defaultManager removeItemAtPath:ack error:NULL];
    [[NSString stringWithFormat:@"%@-%@", self.row[@"id"], name] writeToFile:[self file:@"shot.req"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    self.shooting = YES;
    [self poll:0.05 limit:12 until:^BOOL{ return [NSFileManager.defaultManager fileExistsAtPath:ack]; } then:^(BOOL met) {
        self.shooting = NO;
        if (!met) { [self event:@"shot-timeout" info:@{@"name": name}]; }
        self.lastFrame = 0;
        then();
    }];
}

// 앱이 띄운 창: 내용을 적고, 화면을 찍을 틈을 준 뒤 취소(없으면 첫 단추)로 닫는다. 단추의 처리기도 그대로 부른다.
- (void)handlePresented {
    UIViewController *p = self.vc.presentedViewController;
    if (p == nil || p.isBeingDismissed || p.isBeingPresented || p == self.handled || self.shooting) { return; }
    self.handled = p;
    if ([p isKindOfClass:UIAlertController.class]) {
        UIAlertController *a = (UIAlertController *)p;
        [self event:@"alert" info:@{@"title": a.title ?: @"", @"message": [a.message substringToIndex:MIN(a.message.length, 200)] ?: @"", @"actions": [a.actions valueForKey:@"title"] ?: @[]}];
        NSUInteger n = [self.row[@"alerts"] unsignedIntegerValue] + 1; self.row[@"alerts"] = @(n);
        SVBlock close = ^{
            UIAlertAction *pick = a.actions.firstObject;
            for (UIAlertAction *x in a.actions) { if (x.style == UIAlertActionStyleCancel) { pick = x; } }
            void (^handler)(UIAlertAction *) = nil;
            @try { handler = [pick valueForKey:@"handler"]; } @catch (__unused NSException *e) {}
            [a dismissViewControllerAnimated:NO completion:^{ if (handler) { handler(pick); } }];
        };
        if (n == 1) { [self shot:@"alert" then:close]; } else { close(); }
    } else {
        [self event:@"screen" info:@{@"class": NSStringFromClass(p.class)}];
        [self shot:@"screen" then:^{ [p dismissViewControllerAnimated:NO completion:nil]; }];
    }
}

- (void)frame:(CADisplayLink *)l {
    if (self.lastFrame > 0 && !self.shooting) {
        CFTimeInterval gap = l.timestamp - self.lastFrame;
        self.maxGap = MAX(self.maxGap, gap);
        if (gap > 0.25) { self.stall += gap; }
    }
    self.lastFrame = l.timestamp;
}

- (NSDictionary *)takeFrames {
    NSDictionary *d = @{@"maxGapMs": @(round(self.maxGap * 1000)), @"stallMs": @(round(self.stall * 1000))};
    self.maxGap = 0; self.stall = 0;
    return d;
}

- (void)prepareWeb {
    id wk = self.web.runtimeWebView;
    if (wk == nil || objc_getAssociatedObject(wk, "sv") != nil) { return; }
    objc_setAssociatedObject(wk, "sv", @YES, OBJC_ASSOCIATION_RETAIN);
    id ucc = [[wk valueForKey:@"configuration"] valueForKey:@"userContentController"];
    id s = ((id (*)(id, SEL, id, NSInteger, BOOL))objc_msgSend)([NSClassFromString(@"WKUserScript") alloc], NSSelectorFromString(@"initWithSource:injectionTime:forMainFrameOnly:"), [self source:@"survey_start.js"], 0, YES);
    ((void (*)(id, SEL, id))objc_msgSend)(ucc, NSSelectorFromString(@"addUserScript:"), s);
}

#pragma mark 진행

- (void)start {
    for (UIWindowScene *sc in UIApplication.sharedApplication.connectedScenes) {
        for (UIWindow *w in sc.windows) { if ([w.rootViewController isKindOfClass:ViewController.class]) { self.vc = (ViewController *)w.rootViewController; } }
    }
    self.dir = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"survey"];
    self.sites = [NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:[self file:@"sites.json"]] options:0 error:NULL];
    self.index = [self source:@"next"].integerValue;
    self.link = [CADisplayLink displayLinkWithTarget:self selector:@selector(frame:)];
    [self.link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    SEL sel = NSSelectorFromString(@"webView:decidePolicyForNavigationResponse:decisionHandler:");
    Method m = class_getInstanceMethod(BrowserWebView.class, sel);
    void (*orig)(id, SEL, id, id, id) = (void *)method_getImplementation(m);
    __weak SiteSurvey *weak = self;
    method_setImplementation(m, imp_implementationWithBlock(^(id me, id wv, id resp, id handler) {
        @try {
            if ([[resp valueForKey:@"forMainFrame"] boolValue]) {
                NSURLResponse *r = [resp valueForKey:@"response"];
                weak.mime = r.MIMEType;
                weak.status = [r isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)r).statusCode : 0;
            }
        } @catch (__unused NSException *e) {}
        orig(me, sel, wv, resp, handler);
    }));
    SEL sel2 = @selector(webViewDidCommitNavigation:);
    Method m2 = class_getInstanceMethod(ViewController.class, sel2);
    void (*orig2)(id, SEL, id) = (void *)method_getImplementation(m2);
    method_setImplementation(m2, imp_implementationWithBlock(^(id me, id wv) { weak.committed += 1; orig2(me, sel2, wv); }));
    self.row = [@{@"events": [NSMutableArray array]} mutableCopy];
    [self next];
}

- (void)next {
    if (self.index >= self.sites.count) { [self phase:@"done"]; return; }
    NSDictionary *site = self.sites[self.index];
    self.row = [@{@"id": site[@"id"], @"url": site[@"url"], @"events": [NSMutableArray array]} mutableCopy];
    [[NSString stringWithFormat:@"%lu", (unsigned long)self.index] writeToFile:[self file:@"next"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    [self phase:@"load"];
    while (self.model.tabs.count > 1) { NSUInteger n = self.model.tabs.count; [self.tabs closeTabAtIndex:n - 1]; if (self.model.tabs.count >= n) { break; } }
    [self.remote setCursorModeEnabled:YES];
    [self.vc browserShowTopNav];
    [self prepareWeb];
    self.t0 = CACurrentMediaTime(); self.status = 0; self.mime = nil; self.committed = 0; self.handled = nil;
    [self takeFrames];
    NSUInteger deaths = self.web.webContentTerminationCount;
    self.row[@"deaths0"] = @(deaths);
    [[BrowserDiagnosticsLog sharedLog] logEvent:@"SITE" detail:[NSString stringWithFormat:@"%@ %@", site[@"id"], site[@"url"]]];
    __block BOOL began = NO;
    __block NSInteger quiet = 0;
    [self.vc openAddressOrSearch:site[@"url"]];
    [self poll:0.25 limit:40 until:^BOOL{
        [self prepareWeb];
        BOOL loading = self.web.isLoading;
        if (loading) { began = YES; quiet = 0; } else { quiet++; }
        if (began && !loading && self.row[@"loadS"] == nil) { self.row[@"loadS"] = self.since; }
        // 로딩이 끝나고 1.5초 동안 새 이동이 없으면 다 열린 것으로 본다(스크립트 이동 대비).
        return began ? quiet >= 6 : (self.since.doubleValue > 8 && !loading);
    } then:^(BOOL met) {
        self.row[@"loaded"] = @(met && began);
        [self after:2.0 run:^{ [self afterLoad]; }];
    }];
}

- (void)afterLoad {
    [self handlePresented];
    self.row[@"load"] = [self takeFrames];
    self.row[@"status"] = @(self.status); self.row[@"mime"] = self.mime ?: @"";
    [self phase:@"probe"];
    SVBlock go = ^{
        [self js:[self source:@"survey_probe.js"] then:^(NSDictionary *a) {
            self.row[@"a"] = a ?: @{};
            self.row[@"zoomWidth"] = @(self.web.cachedLayoutWidth);
            BOOL opened = self.committed > 0;
            self.row[@"opened"] = @(opened);
            [self shot:@"1" then:^{ if (opened) { [self closePopup:a]; } else { self.row[@"click"] = @"not-opened"; [self finish]; } }];
        }];
    };
    if (self.index == 0) {
        // 앱 자신의 ImageIO 가 webp·avif 를 푸는지(엔진이 못 풀 때 앱이 대신 풀 수 있는지) 본다.
        NSDictionary *samples = @{@"webp": @"UklGRjoAAABXRUJQVlA4IC4AAADQAQCdASoEAAQAAoBCJaACdLoB+AADsAD+73bX/hVuGIZqv/vYL7sF92C/1sAA", @"webp-lossless": @"UklGRhwAAABXRUJQVlA4TA8AAAAvA8AAAAcQ/Y/+ByKi/wEA", @"avif": @"AAAAIGZ0eXBhdmlmAAAAAGF2aWZtaWYxbWlhZk1BMUIAAADrbWV0YQAAAAAAAAAhaGRscgAAAAAAAAAAcGljdAAAAAAAAAAAAAAAAAAAAAAOcGl0bQAAAAAAAQAAAB5pbG9jAAAAAEQAAAEAAQAAAAEAAAETAAAAKgAAAChpaW5mAAAAAAABAAAAGmluZmUCAAAAAAEAAGF2MDFDb2xvcgAAAABqaXBycAAAAEtpcGNvAAAAFGlzcGUAAAAAAAAABAAAAAQAAAAQcGl4aQAAAAADCAgIAAAADGF2MUOBAAwAAAAAE2NvbHJuY2x4AAEADQAGgAAAABdpcG1hAAAAAAAAAAEAAQQBAoMEAAAAMm1kYXQSAAoIGAR9ogIaDQgyHBTHh4ZlAgggnlAAAABIWtlc1jIgMQsbXgqRN4A="};
        NSMutableDictionary *io = [NSMutableDictionary dictionary];
        for (NSString *k in samples) {
            UIImage *image = [UIImage imageWithData:[[NSData alloc] initWithBase64EncodedString:samples[k] options:0]];
            io[k] = @(image.size.width);
        }
        io[@"types"] = [(__bridge_transfer NSArray *)CGImageSourceCopyTypeIdentifiers() componentsJoinedByString:@" "];
        self.row[@"imageIO"] = io;
    }
    if (self.index % 25 == 0) {
        [self js:[self source:@"survey_features.js"] then:^(NSDictionary *f) { self.row[@"features"] = f ?: @{}; go(); }];
    } else { go(); }
}

// 화면을 많이 가린 팝업이 있으면 뒤로 버튼이 쓰는 스크립트로 닫아 보고, 닫은 뒤 화면을 남긴다.
- (void)closePopup:(NSDictionary *)a {
    if ([a[@"fixed"] doubleValue] < 0.2) { [self scrollStep:0]; return; }
    __block BOOL finished = NO;
    SVBlock next = ^{ if (!finished) { finished = YES; [self scrollStep:0]; } };
    [self after:15.0 run:next];
    [self.web evaluateJavaScript:BrowserClosePopupScript(YES) completion:^(NSString *result, NSError *error) {
        self.row[@"popup"] = result ?: (error.localizedDescription ?: @"?");
        if (result.length == 0 || [result isEqualToString:@"none"]) { next(); return; }
        [self after:1.2 run:^{
            [self js:[self source:@"survey_probe.js"] then:^(NSDictionary *p) {
                [self.web evaluateJavaScript:@"window.__tvPopupResult||''" completion:^(NSString *how, __unused NSError *e) { self.row[@"popupHow"] = how ?: @""; }];
                self.row[@"popupAfter"] = @{@"fixed": p[@"fixed"] ?: @(-1), @"fixedBy": p[@"fixedBy"] ?: @""};
                [self shot:@"p" then:next];
            }];
        }];
    }];
}

- (CGFloat)offset { return self.web.scrollView.contentOffset.y; }

- (void)scrollStep:(NSInteger)n {
    if (n == 0) {
        [self phase:@"scroll"]; [self takeFrames];
        self.row[@"y0"] = @(self.offset);
        self.row[@"content"] = @(self.web.scrollView.contentSize.height);
        CGRect f = self.remote.cursorView.frame; f.origin = CGPointMake(960, 560); self.remote.cursorView.frame = f;
    }
    if (n < 4) {
        // 링 아래를 한 번 누른 것과 같다(한 화면의 85 %).
        [self handlePresented];
        [self.remote startDpadPageScrollWithDeltaY:self.vc.view.bounds.size.height * 0.85];
        [self after:0.9 run:^{ [self scrollStep:n + 1]; }];
        return;
    }
    self.row[@"scroll"] = [self takeFrames];
    [self after:1.2 run:^{
        self.row[@"y1"] = @(self.offset);
        [self js:[self source:@"survey_probe.js"] then:^(NSDictionary *b) {
            self.row[@"b"] = b ?: @{};
            [self shot:@"2" then:^{
                [self.remote startDpadPageScrollWithDeltaY:-self.vc.view.bounds.size.height * 1.7];
                [self after:1.2 run:^{ self.row[@"y2"] = @(self.offset); [self findLink:0]; }];
            }];
        }];
    }];
}

- (void)findLink:(NSInteger)attempt {
    [self phase:@"click"];
    CGFloat width = self.web.cachedLayoutWidth > 0 ? self.web.cachedLayoutWidth : 1920;
    CGFloat scale = CGRectGetWidth(self.web.frame) / width;
    CGFloat minY = 190 / scale;
    NSString *s = [[self source:@"survey_link.js"] stringByReplacingOccurrencesOfString:@"MINY" withString:[NSString stringWithFormat:@"%.0f", minY]];
    [self js:s then:^(NSDictionary *r) {
        NSDictionary *pick = [r[@"pick"] isKindOfClass:NSDictionary.class] ? r[@"pick"] : nil;
        NSMutableDictionary *c = [(r ?: @{}) mutableCopy]; c[@"attempt"] = @(attempt);
        self.row[@"link"] = c;
        if (pick == nil) {
            if (attempt < 2) {
                [self.remote startDpadPageScrollWithDeltaY:(attempt == 0 ? -1.0 : 1.0) * self.vc.view.bounds.size.height * (attempt == 0 ? 3.0 : 0.85)];
                [self after:1.0 run:^{ [self findLink:attempt + 1]; }];
            } else { self.row[@"click"] = @"no-target"; [self finish]; }
            return;
        }
        CGPoint p = CGPointMake([pick[@"x"] doubleValue] * scale, [pick[@"y"] doubleValue] * scale - MIN(0.0, self.offset));
        p = [self.vc.view convertPoint:p fromView:self.web];
        [self clickAt:p pick:pick];
    }];
}

- (void)clickAt:(CGPoint)p pick:(NSDictionary *)pick {
    CGRect f = self.remote.cursorView.frame; f.origin = p; self.remote.cursorView.frame = f;
    self.row[@"clickPoint"] = @[@(round(p.x)), @(round(p.y))];
    BrowserWebView *old = self.web;
    NSUInteger tabs = self.model.tabs.count;
    NSUInteger alerts = [self.row[@"alerts"] unsignedIntegerValue];
    __block NSString *href0 = @"", *hrefNow = @"";
    __block BOOL asking = NO, began = NO;
    __block NSInteger quiet = 0;
    __block NSString *how = nil;
    [self takeFrames];
    [self js:@"JSON.stringify({u:location.href})" then:^(NSDictionary *u) {
        href0 = u[@"u"] ?: @""; hrefNow = href0;
        CFTimeInterval c0 = CACurrentMediaTime();
        [self.remote handleExternalPrimaryClick];
        self.row[@"clickCallMs"] = @(round((CACurrentMediaTime() - c0) * 1000));
        __block NSDictionary *seen = nil;
        [self js:@"JSON.stringify({c:(window.__sv||{}).click||null})" then:^(NSDictionary *k) { seen = k; self.row[@"clickSeen"] = k ?: @{}; }];
        [self poll:0.25 limit:18 until:^BOOL{
            if (how == nil) {
                if (self.model.tabs.count > tabs) { how = @"new-tab"; }
                else if (self.web != old) { how = @"web-replaced"; }
                else if (![hrefNow isEqualToString:href0]) { how = @"navigated"; }
                if (how != nil) { self.row[@"clickS"] = @(round((CACurrentMediaTime() - c0) * 100) / 100); }
                if (!asking && how == nil) {
                    asking = YES;
                    [self js:@"JSON.stringify({u:location.href})" then:^(NSDictionary *n) { asking = NO; if (n[@"u"]) { hrefNow = n[@"u"]; } }];
                }
            }
            if (self.web.isLoading) { began = YES; quiet = 0; } else { quiet++; }
            CFTimeInterval t = CACurrentMediaTime() - c0;
            if (how != nil) { return quiet >= 5; }
            return t > 8 && !self.web.isLoading;
        } then:^(__unused BOOL met) {
            NSString *res = how ?: ([self.row[@"alerts"] unsignedIntegerValue] > alerts ? @"alert" : (began ? @"loading-only" : @"nothing"));
            self.row[@"click"] = res;
            self.row[@"clickFrames"] = [self takeFrames];
            self.row[@"status2"] = @(self.status);
            [self after:1.2 run:^{
                [self js:[self source:@"survey_probe.js"] then:^(NSDictionary *c) {
                    self.row[@"c"] = c ?: @{};
                    [self shot:@"3" then:^{ if (how != nil) { [self goBack:href0 tabs:tabs old:old]; } else { [self finish]; } }];
                }];
            }];
        }];
    }];
}

- (void)goBack:(NSString *)href0 tabs:(NSUInteger)tabs old:(BrowserWebView *)old {
    [self phase:@"back"];
    __block NSString *now = @"";
    __block BOOL asking = NO;
    NSString *(^clean)(NSString *) = ^NSString *(NSString *u) { return [[u componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"?#"]].firstObject stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"/"]]; };
    [self.vc browserRemoteInputControllerGoBack];
    CFTimeInterval b0 = CACurrentMediaTime();
    __block BOOL again = NO;
    [self poll:0.25 limit:12 until:^BOOL{
        // 첫 번째 뒤로가 팝업을 닫는 데 쓰였으면 한 번 더 누른다.
        if (!again && CACurrentMediaTime() - b0 > 3.5) { again = YES; self.row[@"backTwice"] = @YES; [self.vc browserRemoteInputControllerGoBack]; }
        if (self.model.tabs.count > tabs) { return NO; }
        if (!asking) { asking = YES; [self js:@"JSON.stringify({u:location.href})" then:^(NSDictionary *n) { asking = NO; now = n[@"u"] ?: @""; }]; }
        return now.length > 0 && [clean(now) isEqualToString:clean(href0)];
    } then:^(BOOL met) {
        self.row[@"back"] = met ? @"ok" : @"fail";
        self.row[@"backS"] = @(round((CACurrentMediaTime() - b0) * 100) / 100);
        if (!met) { self.row[@"backAt"] = now; self.row[@"backWant"] = href0; }
        [self finish];
    }];
}

- (void)finish {
    [self handlePresented];
    self.row[@"deaths"] = @(self.web.webContentTerminationCount);
    self.row[@"mem"] = [[BrowserDiagnosticsLog sharedLog] memoryFootprintSummary];
    self.row[@"total"] = self.since;
    NSData *d = [NSJSONSerialization dataWithJSONObject:self.row options:0 error:NULL];
    NSString *path = [self file:@"results.jsonl"];
    if (![NSFileManager.defaultManager fileExistsAtPath:path]) { [NSData.data writeToFile:path atomically:NO]; }
    NSFileHandle *h = [NSFileHandle fileHandleForWritingAtPath:path];
    [h seekToEndOfFile]; [h writeData:d ?: [@"{}" dataUsingEncoding:NSUTF8StringEncoding]]; [h writeData:[@"\n" dataUsingEncoding:NSUTF8StringEncoding]]; [h closeFile];
    self.index += 1;
    [[NSString stringWithFormat:@"%lu", (unsigned long)self.index] writeToFile:[self file:@"next"] atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    [self after:0.4 run:^{ [self next]; }];
}

@end
