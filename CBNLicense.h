/*
 * iPhone 18 配置助手 - 定制模块
 * Copyright (C) 2026 xiaowang
 * 本文件为 iphone18promax5ga（Copyright (C) 2026 biglod, GPL-3.0-or-later）
 * 的修改版衍生作品，整体以 GPL-3.0-or-later 授权（见 LICENSE、NOTICE.txt、
 * MODIFICATIONS.txt）。
 */

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// 离线 RSA 一机一码授权 + 设备信息上报
@interface CBNLicense : NSObject

+ (instancetype)shared;

// 当前设备码（用于向作者申请激活码），格式 XXXX-XXXX-XXXX-XXXX
- (NSString *)deviceCode;

// 是否已激活且未过期（从 Keychain 读取并验签）
- (BOOL)isActivated;

// 已保存激活码的到期说明，未激活返回 nil
- (nullable NSString *)activationSummary;

// 校验并保存激活码；失败时通过 errMsg 返回原因
- (BOOL)activateWithCode:(NSString *)code error:(NSString * _Nullable * _Nullable)errMsg;

// 清除本机激活状态
- (void)deactivate;

// 尝试自动读取 IMEI（私有接口 / 提权后系统文件多路径尝试，读不到返回 nil）
- (nullable NSString *)tryReadIMEI;

// 异步上报设备信息到后台（静默失败，不影响 App 使用）
- (void)reportDeviceInfoWithIMEI:(nullable NSString *)imei;

// 设备信息字典（型号、系统版本、IDFV、设备码、IMEI 等）
- (NSDictionary<NSString *, NSString *> *)deviceInfo;

@end

NS_ASSUME_NONNULL_END
