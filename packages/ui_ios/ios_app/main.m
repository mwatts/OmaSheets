#import <UIKit/UIKit.h>
#import "BloodViewController.h"

@interface OmaSheetsSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property(strong, nonatomic) UIWindow *window;
@end

@implementation OmaSheetsSceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session
      options:(UISceneConnectionOptions *)connectionOptions {
    (void)session;
    (void)connectionOptions;
    if (![scene isKindOfClass:[UIWindowScene class]]) return;
    UIWindowScene *ws = (UIWindowScene *)scene;
    UIWindow *win = [[UIWindow alloc] initWithWindowScene:ws];
    NSURL *demoURL = [[NSBundle mainBundle] URLForResource:@"demo" withExtension:@"xlsx"];
    BloodViewController *vc = [[BloodViewController alloc] initWithSnapshotURL:demoURL];
    win.rootViewController = vc;
    self.window = win;
    [win makeKeyAndVisible];
}
@end

@interface OmaSheetsAppDelegate : UIResponder <UIApplicationDelegate>
@end

@implementation OmaSheetsAppDelegate
- (UISceneConfiguration *)application:(UIApplication *)application
configurationForConnectingSceneSession:(UISceneSession *)connectingSceneSession
                               options:(UISceneConnectionOptions *)options {
    (void)application;
    (void)options;
    UISceneConfiguration *cfg = [[UISceneConfiguration alloc] initWithName:@"Default"
                                                              sessionRole:connectingSceneSession.role];
    cfg.delegateClass = [OmaSheetsSceneDelegate class];
    return cfg;
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([OmaSheetsAppDelegate class]));
    }
}
