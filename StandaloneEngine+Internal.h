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

#import "StandaloneEngine.h"

NS_ASSUME_NONNULL_BEGIN

@interface StandaloneEngine ()
@property (atomic, assign) BOOL usbTaskRunning;
@property (atomic, assign) BOOL usbPaused;
@property (nonatomic, strong, nullable) NSString *lastUsbTaskId;
@property (nonatomic, strong, nullable) NSTimer *usbTimer;
@property (nonatomic, copy, nullable) void (^logHandler)(NSString *message);
@property (nonatomic, strong) NSLock *opLock;
@property (nonatomic, strong) NSMutableArray<NSString *> *runtimeCreatedFiles;
@property (nonatomic, strong) NSMutableArray<NSString *> *runtimeCreatedDirs;
- (NSArray<NSDictionary *> *)bundledAssetsSpecForCarrierType:(NSString *)type;
- (NSDictionary *)officialBaseDictForCarrierType:(NSString *)type;
- (BOOL)restoreLastSnapshotWithError:(NSError *_Nullable *_Nullable)error;
- (BOOL)restoreFromSnapshotDirUnlocked:(NSString *)baseDir error:(NSError *_Nullable *_Nullable)error;
- (BOOL)installOtherCarrierForSlot:(NSString *)s carrierType:(NSString *)cType error:(NSError *_Nullable *_Nullable)error;
- (void)writeCreatedFiles:(NSArray *)cf dirs:(NSArray *)cd toSnapshotDir:(NSString *)dir mergeWithBaseline:(BOOL)merge;
@end

@interface StandaloneEngine (DiagnosticsAndUSBInternal)
- (void)pollUsbTaskTick;
@end

NSData *_Nullable SA_LoadAndVerifyBundledAsset(NSString *filename, NSString *expectedSHA, NSString *_Nullable *_Nullable errOut);

NS_ASSUME_NONNULL_END
