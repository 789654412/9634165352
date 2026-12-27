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

// 18 Pro 锁定 IPCC：全自动扫描 Overlay、写入 IMS 注册代码并锁定目录
- (NSDictionary *)ipccLockStatus;
- (BOOL)lockIPCCWithError:(NSError *_Nullable *_Nullable)error;
- (BOOL)unlockIPCCWithError:(NSError *_Nullable *_Nullable)error;
/// 恢复默认：优先按最近一次备份还原，无备份则清除自动写入的 IMS 注册代码，并解锁目录
- (BOOL)restoreDefaultIPCCWithError:(NSError *_Nullable *_Nullable)error;
/// 只读目录查看（限 Carrier Bundles 目录树）
- (NSArray<NSDictionary *> *)ipccDirectoryEntriesAtPath:(NSString *)path;
- (NSString *)ipccFileContentAtPath:(NSString *)path;

@property (nonatomic, copy, nullable) CBNProgressBlock progressHandler;
- (void)log:(NSString *)fmt, ... NS_FORMAT_FUNCTION(1, 2);
- (NSString *)carrierNameForSlot:(NSString *)slot;

@end

NS_ASSUME_NONNULL_END
