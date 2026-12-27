#import <UIKit/UIKit.h>
// 初始化全局玻璃背景与导航栏 / 标签栏材质（AppDelegate 启动时调用一次）
void CBNSetupGlassAppearance(UIWindow *window);

@interface CBNActivationViewController : UIViewController
@end

@interface ViewController : UIViewController
@end
@interface LockedIPCCViewController : UIViewController
@end
@interface IPCCFileBrowserViewController : UIViewController
- (instancetype)initWithPath:(NSString *)path;
@end
