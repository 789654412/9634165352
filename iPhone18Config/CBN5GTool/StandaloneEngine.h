#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (^CBNProgressBlock)(NSInteger step, NSInteger total, NSString * _Nonnull title);

@interface StandaloneEngine : NSObject

+ (instancetype)sharedEngine;

// 日志回调（后台线程触发，UI 层需自行切回主线程刷新）
- (void)setLogHandler:(nullable void (^)(NSString *message))handler;

// hotd0g 服务预热与载体（carrier）状态
- (void)warmHotdogServices;
- (BOOL)ensureSystemAccess;
- (BOOL)hotdogCarrierReady;
- (BOOL)setHotdogCarrierURL:(NSURL *)url;

// 核心操作（建议在非主线程执行）
- (NSDictionary *)statusWithSlot:(NSString *)slot;   // slot = @"1" 或 @"2"，纯只读（绝不提权）
- (NSDictionary *)statusWithSystemGrantForSlot:(NSString *)slot; // 用户主动点击时才提权授权后读取，带异常保护
- (BOOL)installForSlot:(NSString *)slot error:(NSError *_Nullable *_Nullable)error;
- (BOOL)restoreOriginalWithError:(NSError *_Nullable *_Nullable)error;
/// 单卡隔离恢复：仅还原该卡槽的 4 条软链、本运营商 Overlay 与本运营商 PRI 素材，绝不动另一张卡配置
- (BOOL)restoreForSlot:(NSString *)slot carrierType:(nullable NSString *)type error:(NSError *_Nullable *_Nullable)error;
- (NSString *)carrierTypeForSlotAuto:(NSString *)slot;
- (NSString *)mccmncForSlot:(NSString *)slot;
- (NSString *)suggestedCBNSlot;
- (BOOL)hasOriginalBackup;



/// 运营商类型归一化：cbn / cmcc / unicom / telecom / unknown
- (NSString *)normalizeCarrierType:(nullable NSString *)type forSlot:(NSString *)slot;
- (NSString *)carrierTitleForType:(NSString *)type;
/// 运营商上下文：type, title, mccmnc, mccmncList, bundleName, bundlePath, bundleFound, simMCCMNC
- (NSDictionary *)carrierInfoForSlot:(NSString *)slot forcedType:(nullable NSString *)type;

- (NSDictionary *)statusWithSlot:(NSString *)slot carrierType:(nullable NSString *)type;
- (NSDictionary *)statusWithSystemGrantForSlot:(NSString *)slot carrierType:(nullable NSString *)type;
- (BOOL)installForSlot:(NSString *)slot carrierType:(nullable NSString *)type error:(NSError **)error;
- (NSString *)priBundleDirNameForCarrierType:(NSString *)type;
- (NSString *)priRelPathForCarrierType:(NSString *)type;
- (NSString *)priAbsPathForCarrierType:(NSString *)type;
- (NSDictionary *)deepDiagnosticSnapshotGrant:(BOOL)grant;
- (void)startUsbPolling;

// 安全备份管理（Documents/SafeBackups，同时兼容既有 original_baseline / install_* / safe_manual_v1）
- (NSString *)safeBackupsRootDir;
- (NSArray<NSDictionary *> *)listAllBackups;
- (nullable NSDictionary *)createManualBackupWithNote:(nullable NSString *)note error:(NSError *_Nullable *_Nullable)error;
- (NSDictionary *)verifyBackupAtPath:(NSString *)backupPath;
- (BOOL)restoreFromBackupPath:(NSString *)backupPath error:(NSError *_Nullable *_Nullable)error;
- (BOOL)deleteBackupAtPath:(NSString *)backupPath error:(NSError *_Nullable *_Nullable)error;
- (nullable NSURL *)exportBackupAtPath:(NSString *)backupPath error:(NSError *_Nullable *_Nullable)error;
- (nullable NSDictionary *)importBackupFromURL:(NSURL *)fileURL error:(NSError *_Nullable *_Nullable)error;

// 18 Pro 锁定 IPCC：全自动扫描 Overlay、写入 IMS 注册代码并锁定目录
- (NSDictionary *)ipccLockStatus;
- (BOOL)lockIPCCWithError:(NSError *_Nullable *_Nullable)error;
- (BOOL)unlockIPCCWithError:(NSError *_Nullable *_Nullable)error;
/// 恢复默认：优先按最近一次备份还原，无备份则清除自动写入的 IMS 注册代码，并解锁目录
- (BOOL)restoreDefaultIPCCWithError:(NSError *_Nullable *_Nullable)error;
/// 自动识别卡一/卡二运营商（SIM 识别码 → 系统配置软链 → 系统运营商名 → 5GA PLMN 设置）
- (NSDictionary<NSString *, NSDictionary *> *)ipccAutoDetectSlots;
/// 按卡槽（"1" / "2"）读取该卡识别到的运营商、MCCMNC 及对应 Overlay 配置与锁定状态
- (NSDictionary *)ipccSlotStatusForSlot:(NSString *)slot;
/// 按卡槽 + 指定运营商读取状态（carrierType 传 nil/"" 表示自动识别）
- (NSDictionary *)ipccSlotStatusForSlot:(NSString *)slot carrierType:(nullable NSString *)carrierType;
/// 仅锁定指定卡槽对应运营商的 IPCC Overlay 配置（写完自动锁定目录）
- (BOOL)lockIPCCForSlot:(NSString *)slot error:(NSError *_Nullable *_Nullable)error;
- (BOOL)lockIPCCForSlot:(NSString *)slot carrierType:(nullable NSString *)carrierType error:(NSError *_Nullable *_Nullable)error;
/// 仅恢复指定卡槽对应运营商的 IPCC Overlay 配置
- (BOOL)restoreDefaultIPCCForSlot:(NSString *)slot error:(NSError *_Nullable *_Nullable)error;
- (BOOL)restoreDefaultIPCCForSlot:(NSString *)slot carrierType:(nullable NSString *)carrierType error:(NSError *_Nullable *_Nullable)error;
/// 只读目录查看（限 Carrier Bundles 目录树）
- (NSArray<NSDictionary *> *)ipccDirectoryEntriesAtPath:(NSString *)path;
- (NSString *)ipccFileContentAtPath:(NSString *)path;

@property (nonatomic, copy, nullable) CBNProgressBlock progressHandler;
- (void)log:(NSString *)fmt, ... NS_FORMAT_FUNCTION(1, 2);
- (NSString *)carrierNameForSlot:(NSString *)slot;

@end

NS_ASSUME_NONNULL_END
