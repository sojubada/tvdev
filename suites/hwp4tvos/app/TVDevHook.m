// 시험 앱에만 들어간다. 실행 인자 -tvdev.suite YES 가 있을 때만 시험을 시작한다.
#import <UIKit/UIKit.h>

__attribute__((constructor)) static void tvdev_hook(void) {
    if (![NSProcessInfo.processInfo.arguments containsObject:@"-tvdev.suite"]) return;
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidFinishLaunchingNotification object:nil
                                                     queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n) {
        Class c = NSClassFromString(@"TVDevSuite");
        SEL s = NSSelectorFromString(@"start");
        if ([c respondsToSelector:s]) ((void (*)(id, SEL))[c methodForSelector:s])(c, s);
    }];
}
