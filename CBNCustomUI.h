/*
 * iPhone 18 配置助手 - 定制模块
 * Copyright (C) 2026 xiaowang
 * 本文件为 iphone18promax5ga（Copyright (C) 2026 biglod, GPL-3.0-or-later）
 * 的修改版衍生作品，整体以 GPL-3.0-or-later 授权（见 LICENSE、NOTICE.txt、
 * MODIFICATIONS.txt）。
 */

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

void CBNSetupGlassAppearance(UIWindow *window);

@interface CBNActivationViewController : UIViewController
@end

@interface LockedIPCCViewController : UIViewController
@end

@interface IPCCFileBrowserViewController : UIViewController
- (instancetype)initWithPath:(nullable NSString *)path;
@end

@interface CBNSpeedTester : NSObject
+ (void)startWithProgress:(void (^)(NSString *stage))onStage
               completion:(void (^)(double downMbps, double upMbps, double latencyMs, NSString *error))completion;
@end

NS_ASSUME_NONNULL_END
