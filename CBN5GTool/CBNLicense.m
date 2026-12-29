/*
 * iPhone 18 配置助手 - 定制模块
 * Copyright (C) 2026 xiaowang
 * 本文件为 iphone18promax5ga（Copyright (C) 2026 biglod, GPL-3.0-or-later）
 * 的修改版衍生作品，整体以 GPL-3.0-or-later 授权（见 LICENSE、NOTICE.txt、
 * MODIFICATIONS.txt）。
 */

#import "CBNLicense.h"
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>
#import <CommonCrypto/CommonHMAC.h>
#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <sys/sysctl.h>
#import <stdio.h>

// 短码校验密钥（与 LicenseTool/generate_license.py 中 HMAC_KEY 保持一致）
static NSString * const kCBNLicenseHMACKey = @"CBN18PM-LIC-2026-7f3c9a21";

static NSString * const kCBNLicenseKeychainService = @"com.xiaowang.18ipcc.license";
static NSString * const kCBNLicenseKeychainAccount = @"activation";
static NSString * const kCBNLicenseDefaultServer  = @"http://192.168.0.10:8765";
static NSString * const kCBNLicenseActivatedNotif  = @"CBNLicenseDidActivateNotification";
static NSString * const kCBNLicenseSalt            = @"iPhone18Config.License.v1.9f3c7a21";

#pragma mark - 哈希 / 短码工具

static NSString *CBNSHA256Hex(NSData *data) {
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
    NSMutableString *out = [NSMutableString stringWithCapacity:CC_SHA256_DIGEST_LENGTH * 2];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) [out appendFormat:@"%02x", digest[i]];
    return out;
}

static NSString *CBNFormatDeviceCode(NSString *hex16) {
    NSMutableArray *parts = [NSMutableArray array];
    for (NSInteger i = 0; i + 4 <= hex16.length; i += 4) {
        [parts addObject:[hex16 substringWithRange:NSMakeRange(i, 4)]];
    }
    return [parts componentsJoinedByString:@"-"];
}

// 由设备码生成 16 位短激活码（XXXX-XXXX-XXXX-XXXX），与后台 generate_license.py 完全一致
static NSString *CBNShortLicenseCode(NSString *deviceCode) {
    NSData *key = [kCBNLicenseHMACKey dataUsingEncoding:NSUTF8StringEncoding];
    NSData *msg = [deviceCode dataUsingEncoding:NSUTF8StringEncoding];
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CCHmac(kCCHmacAlgSHA256, key.bytes, key.length, msg.bytes, msg.length, digest);
    NSMutableString *hex = [NSMutableString stringWithCapacity:16];
    for (int i = 0; i < 8; i++) [hex appendFormat:@"%02X", digest[i]];
    return CBNFormatDeviceCode(hex);
}

#pragma mark - Keychain

static NSString *CBNKeychainRead(void) {
    NSDictionary *q = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: kCBNLicenseKeychainService,
        (__bridge id)kSecAttrAccount: kCBNLicenseKeychainAccount,
        (__bridge id)kSecReturnData: @YES,
        (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitOne
    };
    CFTypeRef item = NULL;
    OSStatus st = SecItemCopyMatching((__bridge CFDictionaryRef)q, &item);
    if (st != errSecSuccess || item == NULL) return nil;
    NSData *d = (__bridge_transfer NSData *)item;
    return [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
}

static void CBNKeychainDelete(void) {
    NSDictionary *q = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: kCBNLicenseKeychainService,
        (__bridge id)kSecAttrAccount: kCBNLicenseKeychainAccount
    };
    SecItemDelete((__bridge CFDictionaryRef)q);
}

static void CBNKeychainSave(NSString *value) {
    CBNKeychainDelete();
    NSData *d = [value dataUsingEncoding:NSUTF8StringEncoding];
    NSDictionary *q = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: kCBNLicenseKeychainService,
        (__bridge id)kSecAttrAccount: kCBNLicenseKeychainAccount,
        (__bridge id)kSecValueData: d,
        (__bridge id)kSecAttrAccessible: (__bridge id)kSecAttrAccessibleAfterFirstUnlock
    };
    SecItemAdd((__bridge CFDictionaryRef)q, NULL);
}

#pragma mark - IMEI 自动读取尝试

static BOOL CBNLuhnValid(NSString *s) {
    if (s.length != 15) return NO;
    int sum = 0;
    for (NSInteger i = 0; i < 15; i++) {
        unichar c = [s characterAtIndex:i];
        if (c < '0' || c > '9') return NO;
        int d = (int)(c - '0');
        if (i % 2 == 1) { d *= 2; if (d > 9) d -= 9; }
        sum += d;
    }
    return sum % 10 == 0;
}

static NSString *CBNExtractIMEI(NSString *text) {
    if (text.length == 0) return nil;
    NSError *err = nil;
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"(?<!\\d)(\\d{15})(?!\\d)" options:0 error:&err];
    if (!re) return nil;
    NSArray *matches = [re matchesInString:text options:0 range:NSMakeRange(0, text.length)];
    for (NSTextCheckingResult *m in matches) {
        if (m.numberOfRanges < 2) continue;
        NSString *cand = [text substringWithRange:[m rangeAtIndex:1]];
        if (CBNLuhnValid(cand) && ![[cand substringToIndex:6] isEqualToString:@"000000"]) return cand;
    }
    return nil;
}

static NSString *CBNPlistFindIMEI(id obj, int depth) {
    if (depth > 5 || obj == nil) return nil;
    if ([obj isKindOfClass:[NSString class]]) {
        NSString *s = (NSString *)obj;
        if ([s rangeOfString:@"imei" options:NSCaseInsensitiveSearch].location != NSNotFound) return CBNExtractIMEI(s);
        return nil;
    }
    if ([obj isKindOfClass:[NSDictionary class]]) {
        for (NSString *k in (NSDictionary *)obj) {
            if ([k rangeOfString:@"imei" options:NSCaseInsensitiveSearch].location != NSNotFound) {
                NSString *hit = CBNExtractIMEI([NSString stringWithFormat:@"%@", obj[k]]);
                if (hit) return hit;
            }
            NSString *hit = CBNPlistFindIMEI(obj[k], depth + 1);
            if (hit) return hit;
        }
    } else if ([obj isKindOfClass:[NSArray class]]) {
        for (id item in (NSArray *)obj) {
            NSString *hit = CBNPlistFindIMEI(item, depth + 1);
            if (hit) return hit;
        }
    }
    return nil;
}

@implementation CBNLicense

+ (instancetype)shared {
    static CBNLicense *inst = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ inst = [[CBNLicense alloc] init]; });
    return inst;
}

- (NSString *)deviceCode {
    NSString *idfv = [UIDevice currentDevice].identifierForVendor.UUIDString ?: @"";
    NSString *raw = [NSString stringWithFormat:@"%@|%@", idfv, kCBNLicenseSalt];
    NSString *hex = CBNSHA256Hex([raw dataUsingEncoding:NSUTF8StringEncoding]);
    return CBNFormatDeviceCode([hex substringToIndex:16].uppercaseString);
}

- (NSString *)_deviceModel {
    char buf[64] = {0};
    size_t len = sizeof(buf);
    if (sysctlbyname("hw.model", buf, &len, NULL, 0) == 0 && buf[0]) {
        return [NSString stringWithUTF8String:buf];
    }
    return [UIDevice currentDevice].model ?: @"Unknown";
}

- (NSDictionary<NSString *, NSString *> *)deviceInfo {
    NSString *imei = [self tryReadIMEI] ?: @"";
    return @{
        @"device_code": [self deviceCode],
        @"idfv": [UIDevice currentDevice].identifierForVendor.UUIDString ?: @"",
        @"model": [self _deviceModel],
        @"device_name": [UIDevice currentDevice].model ?: @"iPhone",
        @"system_version": [UIDevice currentDevice].systemVersion ?: @"",
        @"imei": imei,
        @"app_version": [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"1.0.0"
    };
}

// 多途径尝试自动读取 IMEI，任何一步失败都不影响主流程
- (NSString *)tryReadIMEI {
    // 1) CoreTelephony 私有函数符号
    @try {
        void *sym = dlsym(RTLD_DEFAULT, "CTGetIMEI");
        if (sym) {
            NSString *(*fn)(void) = (NSString *(*)(void))sym;
            NSString *hit = CBNExtractIMEI(fn());
            if (hit) return hit;
        }
    } @catch (...) {}

    // 2) 私有类 KVC
    @try {
        Class tc = NSClassFromString(@"CTTelephonyNetworkInfo");
        if (tc) {
            id info = [[tc alloc] init];
            for (NSString *key in @[@"imei", @"IMEI", @"subscriberIMEI"]) {
                NSString *hit = CBNExtractIMEI([NSString stringWithFormat:@"%@", [info valueForKey:key]]);
                if (hit) return hit;
            }
        }
    } @catch (...) {}

    // 3) MobileGestalt 私有查询
    @try {
        void *sym = dlsym(RTLD_DEFAULT, "MGCopyAnswer");
        if (sym) {
            CFTypeRef (*fn)(CFStringRef) = (CFTypeRef (*)(CFStringRef))sym;
            CFTypeRef v = fn(CFSTR("IMEI"));
            if (v) {
                NSString *hit = CBNExtractIMEI((__bridge NSString *)v);
                CFRelease(v);
                if (hit) return hit;
            }
        }
    } @catch (...) {}

    // 4) hotd0g 提权后可读的系统 plist
    NSArray *paths = @[
        @"/private/var/mobile/Library/Preferences/com.apple.CommCenter.plist",
        @"/private/var/mobile/Library/Preferences/com.apple.coretelephony.plist",
        @"/private/var/mobile/Library/Preferences/com.apple.mobilephone.plist"
    ];
    for (NSString *p in paths) {
        @try {
            NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:p];
            NSString *hit = CBNPlistFindIMEI(d, 0);
            if (hit) return hit;
        } @catch (...) {}
    }

    // 5) nvram（提权后）
    @try {
        FILE *fp = popen("/usr/sbin/nvram -p 2>/dev/null", "r");
        if (fp) {
            NSMutableData *data = [NSMutableData data];
            char buf[512];
            size_t n = 0;
            while ((n = fread(buf, 1, sizeof(buf), fp)) > 0) [data appendBytes:buf length:n];
            pclose(fp);
            NSString *hit = CBNExtractIMEI([[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding]);
            if (hit) return hit;
        }
    } @catch (...) {}
    return nil;
}

- (BOOL)_verifyCode:(NSString *)code expiry:(long long *)outExpiry {
    NSString *clean = [[[code stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
                        stringByReplacingOccurrencesOfString:@" " withString:@""] uppercaseString];
    NSString *hex = [clean stringByReplacingOccurrencesOfString:@"-" withString:@""];
    if (hex.length != 16) return NO;
    NSString *expected = CBNShortLicenseCode([self deviceCode]);
    if (![CBNFormatDeviceCode(hex) isEqualToString:expected]) return NO;
    if (outExpiry) *outExpiry = 0;
    return YES;
}

- (BOOL)isActivated {
    return [self _verifyCode:CBNKeychainRead() expiry:NULL];
}

- (NSString *)activationSummary {
    long long exp = 0;
    NSString *code = CBNKeychainRead();
    if (![self _verifyCode:code expiry:&exp]) return nil;
    if (exp == 0) return @"永久授权";
    NSDateFormatter *df = [[NSDateFormatter alloc] init];
    df.dateFormat = @"yyyy-MM-dd";
    return [NSString stringWithFormat:@"有效期至 %@", [df stringFromDate:[NSDate dateWithTimeIntervalSince1970:exp]]];
}

- (BOOL)activateWithCode:(NSString *)code error:(NSString * _Nullable * _Nullable)errMsg {
    NSString *clean = [[[code stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
                        stringByReplacingOccurrencesOfString:@" " withString:@""] uppercaseString];
    NSString *hex = [clean stringByReplacingOccurrencesOfString:@"-" withString:@""];
    if (hex.length != 16) {
        if (errMsg) *errMsg = @"激活码格式不正确，应为 16 位短码（XXXX-XXXX-XXXX-XXXX）。";
        return NO;
    }
    clean = CBNFormatDeviceCode(hex);
    if (![self _verifyCode:clean expiry:NULL]) {
        if (errMsg) *errMsg = @"激活码无效，请核对设备码后重新获取。";
        return NO;
    }
    CBNKeychainSave(clean);
    [[NSNotificationCenter defaultCenter] postNotificationName:kCBNLicenseActivatedNotif object:nil];
    [self reportDeviceInfoWithIMEI:nil];
    return YES;
}

- (void)deactivate {
    CBNKeychainDelete();
}

- (NSString *)_serverURL {
    NSString *custom = [[NSUserDefaults standardUserDefaults] stringForKey:@"CBNLicenseServerOverride"];
    return (custom.length ? custom : kCBNLicenseDefaultServer);
}

- (void)reportDeviceInfoWithIMEI:(NSString *)imei {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        @try {
            NSMutableDictionary *info = [[self deviceInfo] mutableCopy];
            if (imei.length) info[@"imei"] = imei;
            info[@"license_key"] = CBNKeychainRead() ?: @"";
            info[@"timestamp"] = [NSString stringWithFormat:@"%.0f", [[NSDate date] timeIntervalSince1970]];
            NSData *body = [NSJSONSerialization dataWithJSONObject:info options:0 error:nil];
            if (!body) return;
            NSString *url = [[self _serverURL] stringByAppendingString:@"/api/device/report"];
            NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]
                                                               cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                           timeoutInterval:8.0];
            req.HTTPMethod = @"POST";
            [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
            req.HTTPBody = body;
            // 同步等待一次，确保 App 退到后台前也能发出请求
            dispatch_semaphore_t sem = dispatch_semaphore_create(0);
            [[NSURLSession.sharedSession dataTaskWithRequest:req completionHandler:^(NSData * _Nullable data, NSURLResponse * _Nullable r, NSError * _Nullable e) {
                (void)data; (void)r; (void)e;
                dispatch_semaphore_signal(sem);
            }] resume];
            dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(8.0 * NSEC_PER_SEC)));
        } @catch (...) {}
    });
}

@end
