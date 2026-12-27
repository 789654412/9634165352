#import "AppDelegate.h"
#import "ViewController.h"
#import "CBNLicense.h"
#import "CBNTrace.h"

@implementation AppDelegate

- (UITabBarController *)buildMainTabs {
    ViewController *page5GA = [[ViewController alloc] init];
    UINavigationController *nav5GA = [[UINavigationController alloc] initWithRootViewController:page5GA];
    nav5GA.tabBarItem.title = @"18PM 5GA";

    LockedIPCCViewController *pageIPCC = [[LockedIPCCViewController alloc] init];
    UINavigationController *navIPCC = [[UINavigationController alloc] initWithRootViewController:pageIPCC];
    navIPCC.tabBarItem.title = @"18 Pro 锁定 IPCC";

    UITabBarController *tabs = [[UITabBarController alloc] init];
    tabs.viewControllers = @[nav5GA, navIPCC];
    return tabs;
}

- (void)onLicenseActivated {
    self.window.rootViewController = [self buildMainTabs];
}

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    CBNTraceLog(@"didFinishLaunching enter");
    // 本工具仅使用 hotd0g 路线：避免 worse_query 在无 App Group 的自签环境下操作 Caches 交换
    [[NSUserDefaults standardUserDefaults] setInteger:3 forKey:@"WQAccessRoute"];
    [[NSUserDefaults standardUserDefaults] synchronize];

    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    CBNSetupGlassAppearance(self.window);

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onLicenseActivated) name:@"CBNLicenseDidActivateNotification" object:nil];

    if ([[CBNLicense shared] isActivated]) {
        self.window.rootViewController = [self buildMainTabs];
        [[CBNLicense shared] reportDeviceInfoWithIMEI:nil];
    } else {
        CBNActivationViewController *activation = [[CBNActivationViewController alloc] init];
        self.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:activation];
    }
    [self.window makeKeyAndVisible];
    CBNTraceLog(@"didFinishLaunching done (window visible)");
    return YES;
}
@end
