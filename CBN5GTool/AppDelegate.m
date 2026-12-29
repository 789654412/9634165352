/*
 * 基于 iphone18promax5ga (Operator 5GA Helper / 运营商5GA助手)
 * Copyright (C) 2026 biglod <biglod@163.com>
 * Official Repository: https://github.com/biglod/iphone18promax5ga
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * 本文件为上述 GPL-3.0-or-later 项目的修改版本。
 * 修改者：xiaowang，修改日期：2026-12-29（详见 MODIFICATIONS.txt）。
 * 第三方组件 Vendor/WQAccess 著作权归各自作者所有（见 NOTICE.txt）。
 * 分发时必须保留本声明并依据 GPL-3.0 第 6 条提供对应源代码。
 */

#import "AppDelegate.h"
#import "ViewController.h"
#import "CBNCustomUI.h"
#import "StandaloneEngine.h"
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
- (void)applicationDidEnterBackground:(UIApplication *)application {
    [[StandaloneEngine sharedEngine] pauseUsbPolling];
}

- (void)applicationWillEnterForeground:(UIApplication *)application {
    [[StandaloneEngine sharedEngine] resumeUsbPolling];
}
@end
