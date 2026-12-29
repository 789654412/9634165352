/*
 * iPhone 18 配置助手 - 定制模块
 * Copyright (C) 2026 xiaowang
 * 本文件为 iphone18promax5ga（Copyright (C) 2026 biglod, GPL-3.0-or-later）
 * 的修改版衍生作品，整体以 GPL-3.0-or-later 授权（见 LICENSE、NOTICE.txt、
 * MODIFICATIONS.txt）。
 */

#import "SceneDelegate.h"
#import "AppDelegate.h"

@implementation SceneDelegate

// iOS 27 起必须使用 UIScene 生命周期；此处把 AppDelegate 已创建的 window
// 挂接到系统分配的 UIWindowScene 上，保留原有 AppDelegate 启动与激活逻辑不变。
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)connectionOptions {
    if (![scene isKindOfClass:[UIWindowScene class]]) return;
    UIWindowScene *windowScene = (UIWindowScene *)scene;
    AppDelegate *appDelegate = (AppDelegate *)[UIApplication sharedApplication].delegate;
    UIWindow *appWindow = appDelegate.window;
    if (!appWindow) {
        appWindow = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
        appDelegate.window = appWindow;
    }
    appWindow.windowScene = windowScene;
    self.window = appWindow;
    [appWindow makeKeyAndVisible];
}

@end
