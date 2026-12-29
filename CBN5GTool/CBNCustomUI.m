/*
 * iPhone 18 配置助手 - 定制模块
 * Copyright (C) 2026 xiaowang
 * 本文件为 iphone18promax5ga（Copyright (C) 2026 biglod, GPL-3.0-or-later）
 * 的修改版衍生作品，整体以 GPL-3.0-or-later 授权（见 LICENSE、NOTICE.txt、
 * MODIFICATIONS.txt）。
 */

#import "CBNCustomUI.h"
#import "UIHelpers.h"
#import "StandaloneEngine.h"
#import "CBNLicense.h"
#import "CBNTrace.h"
#import <QuartzCore/QuartzCore.h>
#import <stdlib.h>

static UIColor *CBNIndigo(void)    { return [UIColor colorWithRed:0.30 green:0.24 blue:0.82 alpha:1.0]; }
static UIColor *CBNPurple(void)    { return [UIColor colorWithRed:0.52 green:0.28 blue:0.86 alpha:1.0]; }
static UIColor *CBNCardBg(void)    { return [UIColor colorWithRed:0.99 green:0.99 blue:1.00 alpha:0.98]; }
static UIColor *CBNCardBorder(void){ return [UIColor colorWithRed:0.78 green:0.84 blue:0.96 alpha:1.0]; }

static BOOL CBNColorIsBlue(UIColor *c) {
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![c getRed:&r green:&g blue:&b alpha:&a]) return NO;
    return (a > 0.7 && b > 0.6 && r < 0.35);
}

static UIImage *CBNNavGradientImage(void) {
    CGSize s = CGSizeMake(1, 64);
    UIGraphicsImageRenderer *rend = [[UIGraphicsImageRenderer alloc] initWithSize:s];
    return [rend imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        CGFloat comps[8] = {0.09, 0.36, 0.88, 1.0, 0.30, 0.24, 0.82, 1.0};
        CGFloat locs[2] = {0.0, 1.0};
        CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comps, locs, 2);
        CGContextDrawLinearGradient(ctx.CGContext, grad, CGPointMake(0, 0), CGPointMake(s.width, s.height), 0);
        CGGradientRelease(grad);
        CGColorSpaceRelease(cs);
    }];
}

// 柔和彩色光晕背景，让玻璃有可透视的层次
@interface CBNGlassBackgroundView : UIView
@property (nonatomic, strong) CAGradientLayer *baseLayer;
@property (nonatomic, strong) NSArray<CAGradientLayer *> *blobLayers;
@end

@implementation CBNGlassBackgroundView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = CBNBg();
        self.userInteractionEnabled = NO;

        _baseLayer = [CAGradientLayer layer];
        _baseLayer.colors = @[
            (id)[UIColor colorWithRed:0.75 green:0.86 blue:1.00 alpha:1].CGColor,
            (id)[UIColor colorWithRed:0.88 green:0.82 blue:1.00 alpha:1].CGColor,
            (id)[UIColor colorWithRed:0.76 green:0.96 blue:0.96 alpha:1].CGColor
        ];
        _baseLayer.startPoint = CGPointMake(0, 0);
        _baseLayer.endPoint = CGPointMake(1, 1);
        [self.layer insertSublayer:_baseLayer atIndex:0];

        NSArray *palettes = @[
            @[(id)[UIColor colorWithRed:0.22 green:0.52 blue:1.00 alpha:0.62].CGColor,
              (id)[UIColor colorWithRed:0.22 green:0.52 blue:1.00 alpha:0.00].CGColor],
            @[(id)[UIColor colorWithRed:0.62 green:0.36 blue:0.98 alpha:0.50].CGColor,
              (id)[UIColor colorWithRed:0.62 green:0.36 blue:0.98 alpha:0.00].CGColor],
            @[(id)[UIColor colorWithRed:0.12 green:0.80 blue:0.84 alpha:0.46].CGColor,
              (id)[UIColor colorWithRed:0.12 green:0.80 blue:0.84 alpha:0.00].CGColor]
        ];
        NSMutableArray *blobs = [NSMutableArray array];
        for (NSArray *colors in palettes) {
            CAGradientLayer *g = [CAGradientLayer layer];
            g.type = kCAGradientLayerRadial;
            g.colors = colors;
            [self.layer insertSublayer:g above:_baseLayer];
            [blobs addObject:g];
        }
        _blobLayers = blobs;
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    _baseLayer.frame = self.bounds;
    if (_blobLayers.count >= 3) {
        CGFloat d1 = MAX(w, h) * 1.05;
        _blobLayers[0].frame = CGRectMake(-w * 0.32, -h * 0.22, d1, d1);
        CGFloat d2 = MAX(w, h) * 0.90;
        _blobLayers[1].frame = CGRectMake(w - d2 * 0.62, h * 0.24, d2, d2);
        CGFloat d3 = MAX(w, h) * 0.95;
        _blobLayers[2].frame = CGRectMake(-w * 0.25, h - d3 * 0.58, d3, d3);
    }
}

@end

void CBNSetupGlassAppearance(UIWindow *window) {
    window.backgroundColor = CBNBg();
    window.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    CBNGlassBackgroundView *bg = [[CBNGlassBackgroundView alloc] initWithFrame:window.bounds];
    bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [window insertSubview:bg atIndex:0];

    UINavigationBarAppearance *navApp = [[UINavigationBarAppearance alloc] init];
    [navApp configureWithOpaqueBackground];
    navApp.backgroundColor = CBNBlue();
    navApp.backgroundImage = CBNNavGradientImage();
    navApp.shadowColor = [UIColor clearColor];
    navApp.titleTextAttributes = @{ NSForegroundColorAttributeName: [UIColor whiteColor] };
    navApp.largeTitleTextAttributes = @{ NSForegroundColorAttributeName: [UIColor whiteColor] };
    [UINavigationBar appearance].standardAppearance = navApp;
    [UINavigationBar appearance].scrollEdgeAppearance = navApp;
    [UINavigationBar appearance].compactAppearance = navApp;
    [UINavigationBar appearance].tintColor = [UIColor whiteColor];

    UITabBarAppearance *tabApp = [[UITabBarAppearance alloc] init];
    [tabApp configureWithOpaqueBackground];
    tabApp.backgroundColor = [UIColor colorWithRed:0.98 green:0.99 blue:1.0 alpha:1.0];
    tabApp.shadowColor = [UIColor colorWithRed:0.78 green:0.84 blue:0.95 alpha:1.0];
    [UITabBar appearance].standardAppearance = tabApp;
    [UITabBar appearance].scrollEdgeAppearance = tabApp;
    [UITabBar appearance].tintColor = CBNBlue();
    [UITabBar appearance].unselectedItemTintColor = [UIColor colorWithRed:0.48 green:0.54 blue:0.65 alpha:1.0];
}

static void CBNFill(UIView *sub, UIView *superView) {
    [NSLayoutConstraint activateConstraints:@[
        [sub.topAnchor constraintEqualToAnchor:superView.topAnchor],
        [sub.bottomAnchor constraintEqualToAnchor:superView.bottomAnchor],
        [sub.leadingAnchor constraintEqualToAnchor:superView.leadingAnchor],
        [sub.trailingAnchor constraintEqualToAnchor:superView.trailingAnchor]
    ]];
}

// 以 CAGradientLayer 作为 backing layer 的视图，随 Auto Layout 自动改变渐变尺寸
@interface CBNGradientView : UIView
@property (nonatomic, strong, readonly) CAGradientLayer *gradientLayer;
@end

@implementation CBNGradientView
+ (Class)layerClass { return [CAGradientLayer class]; }
- (CAGradientLayer *)gradientLayer { return (CAGradientLayer *)self.layer; }
@end


// 实色按钮：主按钮蓝紫渐变，危险操作浅红底红字，其余按传入配色实心呈现
static UIButton *MKBtn(NSString *title, UIColor *bg, UIColor *fg, CGFloat radius) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:fg forState:UIControlStateNormal];
    [b setTitleColor:[fg colorWithAlphaComponent:0.55] forState:UIControlStateHighlighted];
    [b setTitleColor:[fg colorWithAlphaComponent:0.45] forState:UIControlStateDisabled];
    b.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    b.layer.cornerRadius = radius;
    b.layer.borderWidth = 1.0;
    b.layer.shadowColor = [UIColor colorWithRed:0.16 green:0.28 blue:0.55 alpha:0.12].CGColor;
    b.layer.shadowOffset = CGSizeMake(0, 4);
    b.layer.shadowRadius = 10.0;
    b.layer.shadowOpacity = 1.0;
    b.translatesAutoresizingMaskIntoConstraints = NO;

    BOOL primary = CBNColorIsBlue(bg);
    CGFloat fr = 0, fgC = 0, fb = 0, fa = 0;
    BOOL redText = [fg getRed:&fr green:&fgC blue:&fb alpha:&fa] && (fr > 0.60 && fgC < 0.40 && fb < 0.40);
    b.backgroundColor = primary ? CBNBlue() : (redText ? [UIColor colorWithRed:1.00 green:0.93 blue:0.92 alpha:1.0] : bg);
    b.layer.borderColor = primary ? [UIColor colorWithRed:0.06 green:0.28 blue:0.74 alpha:1.0].CGColor
                                  : (redText ? [UIColor colorWithRed:0.96 green:0.76 blue:0.74 alpha:1.0].CGColor : CBNCardBorder().CGColor);
    if (primary) {
        CBNGradientView *grad = [[CBNGradientView alloc] init];
        grad.userInteractionEnabled = NO;
        grad.backgroundColor = [UIColor clearColor];
        grad.gradientLayer.colors = @[(id)CBNBlue().CGColor, (id)CBNIndigo().CGColor];
        grad.gradientLayer.startPoint = CGPointMake(0, 0);
        grad.gradientLayer.endPoint = CGPointMake(1, 1);
        grad.layer.cornerRadius = radius;
        grad.layer.masksToBounds = YES;
        grad.translatesAutoresizingMaskIntoConstraints = NO;
        [b insertSubview:grad atIndex:0];
        CBNFill(grad, b);
    }
    return b;
}

#pragma mark - 激活页

@interface CBNActivationViewController () <UITextViewDelegate>
@property (nonatomic, strong) UITextView *codeView;
@property (nonatomic, strong) UITextField *imeiField;
@property (nonatomic, strong) UILabel *hintLabel;
@end

@implementation CBNActivationViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"激活";
    self.view.backgroundColor = [UIColor clearColor];
    self.view.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    self.navigationController.navigationBar.prefersLargeTitles = NO;
    self.navigationController.navigationBar.tintColor = [UIColor whiteColor];
    [self.view addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTapBg)]];

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.alwaysBounceVertical = YES;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];
    CBNFill(scroll, self.view);

    UIStackView *root = [[UIStackView alloc] init];
    root.axis = UILayoutConstraintAxisVertical;
    root.spacing = 14;
    root.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:root];
    [NSLayoutConstraint activateConstraints:@[
        [root.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:24],
        [root.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [root.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor constant:16],
        [root.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor constant:-16]
    ]];

    UIStackView *devStack = nil;
    UIView *devCard = MKCard(&devStack, 10, UIEdgeInsetsMake(18, 18, 18, 18));
    UILabel *appName = MKLabel(@"iPhone 18 配置助手", 22, UIFontWeightBold, CBNInk());
    appName.textAlignment = NSTextAlignmentCenter;
    UILabel *sub = MKLabel(@"本软件需激活后使用，一机一码，请勿泄露设备码与激活码", 12, UIFontWeightRegular, CBNSub());
    sub.textAlignment = NSTextAlignmentCenter;
    UILabel *devTitle = MKLabel(@"本机设备码", 13, UIFontWeightSemibold, CBNSub());
    devTitle.textAlignment = NSTextAlignmentCenter;
    UILabel *devCode = MKLabel([[CBNLicense shared] deviceCode], 22, UIFontWeightBold, CBNBlue());
    devCode.textAlignment = NSTextAlignmentCenter;
    devCode.numberOfLines = 1;
    devCode.adjustsFontSizeToFitWidth = YES;
    UIButton *copyBtn = MKBtn(@"复制设备码", [UIColor whiteColor], CBNBlue(), 10);
    copyBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    [copyBtn.heightAnchor constraintEqualToConstant:38].active = YES;
    [copyBtn addTarget:self action:@selector(onCopyDeviceCode) forControlEvents:UIControlEventTouchUpInside];
    [devStack addArrangedSubview:appName];
    [devStack addArrangedSubview:sub];
    [devStack addArrangedSubview:devTitle];
    [devStack addArrangedSubview:devCode];
    [devStack addArrangedSubview:copyBtn];
    [root addArrangedSubview:devCard];

    UIStackView *inStack = nil;
    UIView *inCard = MKCard(&inStack, 10, UIEdgeInsetsMake(16, 16, 16, 16));
    UILabel *inTitle = MKLabel(@"输入激活码", 14, UIFontWeightSemibold, CBNInk());
    _codeView = [[UITextView alloc] init];
    _codeView.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.55];
    _codeView.layer.cornerRadius = 12;
    _codeView.layer.borderWidth = 1.0;
    _codeView.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.85].CGColor;
    _codeView.font = [UIFont fontWithName:@"Menlo" size:13] ?: [UIFont systemFontOfSize:13];
    _codeView.textContainerInset = UIEdgeInsetsMake(10, 10, 10, 10);
    _codeView.autocapitalizationType = UITextAutocapitalizationTypeNone;
    _codeView.autocorrectionType = UITextAutocorrectionTypeNo;
    _codeView.delegate = self;
    _codeView.translatesAutoresizingMaskIntoConstraints = NO;
    [_codeView.heightAnchor constraintEqualToConstant:96].active = YES;

    _imeiField = [[UITextField alloc] init];
    _imeiField.placeholder = @"可选：自动读取失败时填写 IMEI（拨 *#06# 查看）";
    _imeiField.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.55];
    _imeiField.layer.cornerRadius = 10;
    _imeiField.layer.borderWidth = 1.0;
    _imeiField.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.85].CGColor;
    _imeiField.font = [UIFont systemFontOfSize:13];
    _imeiField.keyboardType = UIKeyboardTypeNumberPad;
    _imeiField.translatesAutoresizingMaskIntoConstraints = NO;
    [_imeiField.heightAnchor constraintEqualToConstant:42].active = YES;

    _hintLabel = MKLabel(@"将设备码发给作者获取激活码；激活时会自动上报手机型号与 IMEI 到后台。", 12, UIFontWeightRegular, CBNSub());
    [inStack addArrangedSubview:inTitle];
    [inStack addArrangedSubview:_codeView];
    [inStack addArrangedSubview:_imeiField];
    [inStack addArrangedSubview:_hintLabel];
    [root addArrangedSubview:inCard];

    UIButton *activateBtn = MKBtn(@"激活", CBNBlue(), [UIColor whiteColor], 14);
    [activateBtn.heightAnchor constraintEqualToConstant:50].active = YES;
    [activateBtn addTarget:self action:@selector(onActivateTapped) forControlEvents:UIControlEventTouchUpInside];
    [root addArrangedSubview:activateBtn];
}

- (void)onTapBg {
    [self.view endEditing:YES];
}

- (void)onCopyDeviceCode {
    [UIPasteboard generalPasteboard].string = [[CBNLicense shared] deviceCode];
    _hintLabel.text = @"设备码已复制，发给作者即可获取激活码。";
    _hintLabel.textColor = CBNGreen();
}

- (void)onActivateTapped {
    [self.view endEditing:YES];
    NSString *err = nil;
    BOOL ok = [[CBNLicense shared] activateWithCode:_codeView.text error:&err];
    if (!ok) {
        _hintLabel.text = err ?: @"激活失败";
        _hintLabel.textColor = [UIColor colorWithRed:0.78 green:0.22 blue:0.20 alpha:1.0];
        return;
    }
    NSString *imei = [_imeiField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (imei.length) [[CBNLicense shared] reportDeviceInfoWithIMEI:imei];
}

- (BOOL)textView:(UITextView *)textView shouldChangeTextInRange:(NSRange)range replacementText:(NSString *)text {
    if ([text isEqualToString:@"\n"]) { [textView resignFirstResponder]; return NO; }
    return YES;
}

@end

@interface CBNTextDetailViewController : UIViewController
- (instancetype)initWithTitle:(NSString *)title reportText:(NSString *)reportText;
@end

@implementation CBNTextDetailViewController {
    NSString *_reportText;
}
- (instancetype)initWithTitle:(NSString *)title reportText:(NSString *)reportText {
    self = [super init];
    if (self) {
        self.title = title;
        _reportText = [reportText copy];
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = CBNBg();
    UITextView *tv = [[UITextView alloc] init];
    tv.translatesAutoresizingMaskIntoConstraints = NO;
    tv.editable = NO;
    tv.font = [UIFont systemFontOfSize:13];
    tv.textColor = CBNInk();
    tv.backgroundColor = [UIColor clearColor];
    tv.text = _reportText;
    [self.view addSubview:tv];
    [NSLayoutConstraint activateConstraints:@[
        [tv.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:12],
        [tv.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [tv.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [tv.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-12]
    ]];
}
@end

@interface IPCCFileBrowserViewController ()
@property (nonatomic, strong) NSString *dirPath;
@property (nonatomic, strong) NSArray<NSDictionary *> *entries;
@property (nonatomic, strong) UIStackView *listStack;
@property (nonatomic, strong) UILabel *pathLabel;
@property (nonatomic, assign) NSInteger mode; // 0=校验结果, 1=目录浏览, 4=全部目录树
@property (nonatomic, strong) NSArray<NSDictionary *> *treeEntries;
@end

@implementation IPCCFileBrowserViewController

- (instancetype)initWithPath:(NSString *)path {
    self = [super init];
    if (self) {
        if (path.length) {
            _dirPath = path;
            _mode = 1;
        } else {
            _dirPath = @"/private/var/mobile/Library/Carrier Bundles/Overlay";
            _mode = 0;
        }
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"校验写入 / 查看目录";
    self.view.backgroundColor = [UIColor clearColor]; // 透出 window 玻璃光晕背景
    self.view.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    self.navigationController.navigationBar.prefersLargeTitles = NO;
    self.navigationController.navigationBar.tintColor = [UIColor whiteColor];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(onReload)];

    UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:@[@"校验写入结果", @"Overlay", @"BundleLinks", @"Carrier Bundles", @"全部目录"]];
    seg.selectedSegmentIndex = self.mode;
    seg.translatesAutoresizingMaskIntoConstraints = NO;
    [seg addTarget:self action:@selector(onSegChanged:) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = seg;

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.alwaysBounceVertical = YES;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];

    UIStackView *root = [[UIStackView alloc] init];
    root.axis = UILayoutConstraintAxisVertical;
    root.spacing = 12;
    root.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:root];
    [NSLayoutConstraint activateConstraints:@[
        [root.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:14],
        [root.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [root.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor constant:16],
        [root.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor constant:-16]
    ]];

    _pathLabel = MKLabel(@"", 11, UIFontWeightRegular, CBNSub());
    _pathLabel.numberOfLines = 2;
    [root addArrangedSubview:_pathLabel];

    _listStack = [[UIStackView alloc] init];
    _listStack.axis = UILayoutConstraintAxisVertical;
    _listStack.spacing = 8;
    _listStack.translatesAutoresizingMaskIntoConstraints = NO;
    [root addArrangedSubview:_listStack];

    [self reloadCurrent];
}

- (void)onReload { [self reloadCurrent]; }

- (void)onSegChanged:(UISegmentedControl *)seg {
    NSArray *paths = @[
        @"",
        @"/private/var/mobile/Library/Carrier Bundles/Overlay",
        @"/private/var/mobile/Library/Carrier Bundles/BundleLinks",
        @"/private/var/mobile/Library/Carrier Bundles",
        @"__ALLDIRS__"
    ];
    if (seg.selectedSegmentIndex < 0 || seg.selectedSegmentIndex >= paths.count) return;
    self.mode = seg.selectedSegmentIndex;
    self.dirPath = paths[self.mode];
    [self reloadCurrent];
}

- (void)reloadCurrent {
    if (self.mode == 0) {
        [self renderVerification];
    } else if (self.mode == 4) {
        [self renderAllDirs];
    } else {
        [self reloadEntries];
    }
}

- (void)clearList {
    for (UIView *v in self.listStack.arrangedSubviews) {
        [self.listStack removeArrangedSubview:v];
        [v removeFromSuperview];
    }
}

// 直接读取 Overlay 配置的 IMS 归属域，给出卡一 / 卡二写入校验结果
- (void)renderVerification {
    [self clearList];
    self.pathLabel.text = @"正在读取卡 1 / 卡 2 的 Overlay IMS 归属域…";
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        StandaloneEngine *eng = [StandaloneEngine sharedEngine];
        NSDictionary *overview = [eng ipccLockStatus];
        NSArray<NSDictionary *> *tree = [eng ipccAllDirectoryTree];
        NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
        NSDictionary *s1 = [eng ipccSlotStatusForSlot:@"1" carrierType:[ud stringForKey:@"ipcc_slot_carrier_1"]];
        NSDictionary *s2 = [eng ipccSlotStatusForSlot:@"2" carrierType:[ud stringForKey:@"ipcc_slot_carrier_2"]];
        dispatch_async(dispatch_get_main_queue(), ^{
            NSArray *all = overview[@"profiles"] ?: @[];
            NSInteger totalMatched = [overview[@"matchedCount"] integerValue];
            NSInteger lockedDirs = 0;
            for (NSDictionary *d in tree) if ([d[@"locked"] boolValue]) lockedDirs++;
            self.pathLabel.text = [NSString stringWithFormat:@"校验写入结果：共 %lu 份 Overlay · 三项全匹配 %ld 份 · Carrier Bundles 目录已锁 %ld/%lu",
                                   (unsigned long)all.count, (long)totalMatched, (long)lockedDirs, (unsigned long)tree.count];
            if (!all.count) {
                UILabel *empty = MKLabel(@"未读取到任何 Overlay 配置。\n请确认已在卡贴程序加载 IPCC、App 已获得系统写入权限，并点右上角刷新重试。",
                                         13, UIFontWeightRegular, [UIColor colorWithRed:0.78 green:0.22 blue:0.20 alpha:1.0]);
                [self.listStack addArrangedSubview:empty];
                return;
            }
            for (NSString *slot in @[@"1", @"2"]) {
                NSDictionary *st = [slot isEqualToString:@"1"] ? s1 : s2;
                NSArray *profiles = st[@"profiles"] ?: @[];
                NSInteger matched = [st[@"matchedCount"] integerValue];
                UIColor *tint = [slot isEqualToString:@"1"] ? CBNBlue() : CBNPurple();
                UIStackView *cardStack = nil;
                UIView *card = MKCard(&cardStack, 6, UIEdgeInsetsMake(14, 14, 14, 14));
                UILabel *head = MKLabel([NSString stringWithFormat:@"卡 %@：%@", slot, st[@"carrierTitle"] ?: @"未识别"],
                                        16, UIFontWeightBold, tint);
                UILabel *sub = MKLabel([NSString stringWithFormat:@"%lu 份配置 · 已匹配 %ld 份 · 来源：%@",
                                        (unsigned long)profiles.count, (long)matched, st[@"detectSource"] ?: @"未识别"],
                                       12, UIFontWeightRegular, CBNSub());
                [cardStack addArrangedSubview:head];
                [cardStack addArrangedSubview:sub];
                if (!profiles.count) {
                    [cardStack addArrangedSubview:MKLabel(@"未找到该卡运营商对应的 Overlay 配置", 12, UIFontWeightRegular, CBNSub())];
                }
                for (NSDictionary *p in profiles) {
                    BOOL ok = [p[@"matched"] boolValue];
                    NSString *cur = [p[@"currentDomain"] length] ? p[@"currentDomain"] : @"（空）";
                    NSString *impi = [p[@"impiFormat"] length] ? p[@"impiFormat"] : @"（空）";
                    NSArray *impuArr = p[@"impuFormat"];
                    NSString *impu = impuArr.count ? [impuArr componentsJoinedByString:@","] : @"（空）";
                    NSString *simKind = [p[@"simIsDict"] boolValue] ? @"SIM=Dictionary" : @"SIM=非字典";
                    NSString *line = [NSString stringWithFormat:@"%@\nMNC %@ · %@\nCarrierDomain(String)：%@\nimpiFormat(String)：%@\nimpuFormat(Array)：[%@]%@",
                                      p[@"fileName"], p[@"mnc"], simKind, cur, impi, impu,
                                      ok ? @"  ✓ 三项匹配" : [NSString stringWithFormat:@"\n应为：%@", p[@"domain"]]];
                    [cardStack addArrangedSubview:MKLabel(line, 11, UIFontWeightRegular, ok ? CBNGreen() : CBNInk())];
                }
                [self.listStack addArrangedSubview:card];
            }
        });
    });
}

// 「全部目录」：树形展示 Carrier Bundles 下所有文件夹及锁状态，点任意行进入该层浏览
- (void)renderAllDirs {
    [self clearList];
    self.treeEntries = @[];
    self.pathLabel.text = @"正在读取 Carrier Bundles 全部目录…";
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSArray *tree = [[StandaloneEngine sharedEngine] ipccAllDirectoryTree] ?: @[];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.mode != 4) return;
            self.treeEntries = tree;
            NSInteger locked = 0;
            for (NSDictionary *d in tree) if ([d[@"locked"] boolValue]) locked++;
            self.pathLabel.text = [NSString stringWithFormat:@"Carrier Bundles 全部文件夹：共 %lu 个目录 · 已锁 %ld 个\n点任意文件夹进入查看内部文件",
                                   (unsigned long)tree.count, (long)locked];
            [self clearList];
            if (!tree.count) {
                UILabel *empty = MKLabel(@"未读取到任何子目录，请确认已获得系统授权并点右上角刷新。",
                                         13, UIFontWeightRegular, [UIColor colorWithRed:0.78 green:0.22 blue:0.20 alpha:1.0]);
                [self.listStack addArrangedSubview:empty];
                return;
            }
            for (NSUInteger i = 0; i < tree.count; i++) {
                NSDictionary *d = tree[i];
                NSInteger depth = [d[@"depth"] integerValue];
                NSString *indent = [@"" stringByPaddingToLength:(NSUInteger)(depth * 2) withString:@"  " startingAtIndex:0];
                BOOL isLocked = [d[@"locked"] boolValue];
                BOOL imm = [d[@"immutable"] boolValue];
                NSString *title = [NSString stringWithFormat:@"%@%@  ·  %@ · %03o%@ · %lu 项  ▸",
                                   indent, d[@"name"], isLocked ? @"已锁" : @"可写",
                                   [d[@"mode"] unsignedIntValue], imm ? @" · uchg" : @"",
                                   (unsigned long)[d[@"fileCount"] unsignedIntegerValue]];
                UIButton *row = [UIButton buttonWithType:UIButtonTypeCustom];
                row.tag = i;
                [row setTitle:title forState:UIControlStateNormal];
                row.titleLabel.numberOfLines = 0;
                row.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
                row.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
                row.contentEdgeInsets = UIEdgeInsetsMake(8, 10, 8, 10);
                [row setTitleColor:isLocked ? CBNBlue() : CBNInk() forState:UIControlStateNormal];
                row.backgroundColor = [UIColor colorWithRed:1.0 green:1.0 blue:1.0 alpha:0.94];
                row.layer.cornerRadius = 10;
                row.layer.borderWidth = 0.5;
                row.layer.borderColor = CBNCardBorder().CGColor;
                [row.heightAnchor constraintEqualToConstant:42].active = YES;
                [row addTarget:self action:@selector(onAllDirTapped:) forControlEvents:UIControlEventTouchUpInside];
                [self.listStack addArrangedSubview:row];
            }
        });
    });
}

- (void)onAllDirTapped:(UIButton *)sender {
    if (sender.tag >= self.treeEntries.count) return;
    NSString *path = self.treeEntries[sender.tag][@"path"];
    IPCCFileBrowserViewController *sub = [[IPCCFileBrowserViewController alloc] initWithPath:path];
    [self.navigationController pushViewController:sub animated:YES];
}

- (void)reloadEntries {
    [self clearList];
    NSString *path = self.dirPath;
    self.pathLabel.text = [NSString stringWithFormat:@"正在读取目录：%@…", path];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSArray *items = [[StandaloneEngine sharedEngine] ipccDirectoryEntriesAtPath:path];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (self.mode == 0 || ![self.dirPath isEqualToString:path]) return;
            [self renderEntries:items];
        });
    });
}

- (void)renderEntries:(NSArray<NSDictionary *> *)items {
    self.entries = items ?: @[];
    self.pathLabel.text = [NSString stringWithFormat:@"当前目录：%@\n共 %lu 项（点文件夹进入，点文件查看内容）", self.dirPath, (unsigned long)self.entries.count];
    [self clearList];
    if (!self.entries.count) {
        UILabel *empty = MKLabel(@"目录列表为空或当前无权读取。\n可切到「校验写入结果」查看已写入的 IMS 归属域，或直接点右上角刷新重试。",
                                 13, UIFontWeightRegular, [UIColor colorWithRed:0.78 green:0.22 blue:0.20 alpha:1.0]);
        [self.listStack addArrangedSubview:empty];
        return;
    }
    for (NSUInteger i = 0; i < self.entries.count; i++) {
        NSDictionary *e = self.entries[i];
        BOOL isDir = [e[@"isDir"] boolValue];
        BOOL isLink = [e[@"isLink"] boolValue];
        BOOL imm = [e[@"immutable"] boolValue];
        NSString *kind = isDir ? @"文件夹" : (isLink ? @"软链" : [NSString stringWithFormat:@"%lld B", [e[@"size"] longLongValue]]);
        NSString *title = [NSString stringWithFormat:@"%@%@  ·  %03o · %@%@",
                           e[@"name"], isDir ? @" ▸" : @"", [e[@"mode"] unsignedIntValue], kind, imm ? @" · uchg" : @""];
        UIButton *b = MKBtn(title, [UIColor whiteColor], CBNInk(), 12);
        b.tag = i;
        b.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
        b.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
        b.titleLabel.numberOfLines = 2;
        b.titleEdgeInsets = UIEdgeInsetsMake(6, 12, 6, 12);
        [b.heightAnchor constraintEqualToConstant:52].active = YES;
        [b addTarget:self action:@selector(onEntryTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.listStack addArrangedSubview:b];
    }
}

- (void)onEntryTapped:(UIButton *)sender {
    if (sender.tag >= self.entries.count) return;
    NSDictionary *e = self.entries[sender.tag];
    NSString *path = e[@"path"];
    if ([e[@"isDir"] boolValue]) {
        IPCCFileBrowserViewController *sub = [[IPCCFileBrowserViewController alloc] initWithPath:path];
        [self.navigationController pushViewController:sub animated:YES];
        return;
    }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *content = [[StandaloneEngine sharedEngine] ipccFileContentAtPath:path];
        dispatch_async(dispatch_get_main_queue(), ^{
            NSString *prefix = [NSString stringWithFormat:@"路径：%@\n权限：%03o%@\n\n",
                                path, [e[@"mode"] unsignedIntValue], [e[@"immutable"] boolValue] ? @"（uchg 不可变）" : @""];
            CBNTextDetailViewController *detail = [[CBNTextDetailViewController alloc] initWithTitle:e[@"name"] reportText:[prefix stringByAppendingString:content]];
            [self.navigationController pushViewController:detail animated:YES];
        });
    });
}

@end

#pragma mark - 18 Pro 锁定 IPCC 页面（全自动）

@interface LockedIPCCViewController ()
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIButton *lockButton;
@property (nonatomic, strong) UIButton *unlockButton;
@property (nonatomic, strong) NSMutableDictionary<NSString *, UILabel *> *slotTitleLabels;
@property (nonatomic, strong) NSMutableDictionary<NSString *, UILabel *> *slotStatusLabels;
@property (nonatomic, strong) NSMutableDictionary<NSString *, UILabel *> *slotSubLabels;
@property (nonatomic, strong) NSMutableDictionary<NSString *, UIStackView *> *slotProfileStacks;
@property (nonatomic, strong) NSMutableDictionary<NSString *, UIButton *> *slotLockButtons;
@property (nonatomic, strong) NSMutableDictionary<NSString *, UIButton *> *slotChooseButtons;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSString *> *slotCarrierTypes;
@property (nonatomic, assign) BOOL busy;
@end

@implementation LockedIPCCViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"18 Pro 锁定 IPCC";
    self.view.backgroundColor = [UIColor clearColor]; // 透出 window 玻璃光晕背景
    self.view.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    self.navigationController.navigationBar.prefersLargeTitles = NO;
    self.navigationController.navigationBar.tintColor = [UIColor whiteColor];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"重新识别" style:UIBarButtonItemStylePlain target:self action:@selector(onRefresh)];

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.alwaysBounceVertical = YES;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];

    UIStackView *root = [[UIStackView alloc] init];
    root.axis = UILayoutConstraintAxisVertical;
    root.spacing = 14;
    root.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:root];
    [NSLayoutConstraint activateConstraints:@[
        [root.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:16],
        [root.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [root.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor constant:16],
        [root.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor constant:-16]
    ]];

    UIStackView *infoStack = nil;
    UIView *card = MKCard(&infoStack, 10, UIEdgeInsetsMake(16, 16, 16, 16));
    UILabel *title = MKLabel(@"双卡 IPCC 锁定", 18, UIFontWeightBold, CBNInk());
    _statusLabel = MKLabel(@"正在自动识别卡一 / 卡二…", 13, UIFontWeightRegular, CBNSub());
    UILabel *note = MKLabel(@"三步操作：\n① 自动识别卡一、卡二（SIM 识别码 → 系统配置软链 → 运营商名）；\n② 识别结果自动填到对应卡片，不准可点「指定运营商」手动改；\n③ 点「锁定卡 1 / 锁定卡 2」分别锁定，或点「一键锁定双卡」。\n\n说明：单卡锁定只改该卡运营商对应的 Overlay 配置；目录锁定（0555 + uchg）是系统级全局的，另一张卡的 IMS 配置不会被改写。若两张卡是同一家运营商，会共用同一批 Overlay。\n\n前置条件：卡贴切模式后重启，屏幕显示英文运营商，两张卡均已在卡贴程序里加载 IPCC。\n\n本工具不破解运营商网络锁；执行前自动备份原配置，写入失败自动回滚。完成后需手动关机再开机生效。", 12, UIFontWeightRegular, CBNSub());
    [infoStack addArrangedSubview:title];
    [infoStack addArrangedSubview:_statusLabel];
    [infoStack addArrangedSubview:note];
    [root addArrangedSubview:card];

    UIButton *detectBtn = MKBtn(@"① 自动识别卡一 / 卡二（重新扫描）", [UIColor colorWithRed:0.30 green:0.58 blue:0.98 alpha:0.12], CBNBlue(), 10);
    detectBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    [detectBtn.heightAnchor constraintEqualToConstant:44].active = YES;
    [detectBtn addTarget:self action:@selector(onRefresh) forControlEvents:UIControlEventTouchUpInside];
    [root addArrangedSubview:detectBtn];

    self.slotTitleLabels = [NSMutableDictionary dictionary];
    self.slotStatusLabels = [NSMutableDictionary dictionary];
    self.slotSubLabels = [NSMutableDictionary dictionary];
    self.slotProfileStacks = [NSMutableDictionary dictionary];
    self.slotLockButtons = [NSMutableDictionary dictionary];
    self.slotChooseButtons = [NSMutableDictionary dictionary];
    self.slotCarrierTypes = [NSMutableDictionary dictionary];
    for (NSString *sl in @[@"1", @"2"]) {
        self.slotCarrierTypes[sl] = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"ipcc_slot_carrier_%@", sl]] ?: @"";
    }
    [root addArrangedSubview:[self buildSlotCardForSlot:@"1"]];
    [root addArrangedSubview:[self buildSlotCardForSlot:@"2"]];

    _lockButton = MKBtn(@"一键锁定双卡 IPCC", CBNBlue(), [UIColor whiteColor], 14);
    [_lockButton.heightAnchor constraintEqualToConstant:50].active = YES;
    [_lockButton addTarget:self action:@selector(onLockTapped) forControlEvents:UIControlEventTouchUpInside];
    [root addArrangedSubview:_lockButton];

    UIButton *restoreBtn = MKBtn(@"恢复默认（清除自动写入）", [UIColor whiteColor], [UIColor colorWithRed:0.78 green:0.22 blue:0.20 alpha:1.0], 14);
    restoreBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    [restoreBtn.heightAnchor constraintEqualToConstant:44].active = YES;
    [restoreBtn addTarget:self action:@selector(onRestoreDefaultTapped) forControlEvents:UIControlEventTouchUpInside];
    [root addArrangedSubview:restoreBtn];

    _unlockButton = MKBtn(@"解锁目录（卡贴菜单 / 恢复配置前）", [UIColor whiteColor], CBNInk(), 14);
    _unlockButton.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    [_unlockButton.heightAnchor constraintEqualToConstant:44].active = YES;
    [_unlockButton addTarget:self action:@selector(onUnlockTapped) forControlEvents:UIControlEventTouchUpInside];
    [root addArrangedSubview:_unlockButton];

    UIButton *browseBtn = MKBtn(@"查看目录 / 校验写入结果", [UIColor whiteColor], CBNBlue(), 14);
    browseBtn.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    [browseBtn.heightAnchor constraintEqualToConstant:44].active = YES;
    [browseBtn addTarget:self action:@selector(onBrowseTapped) forControlEvents:UIControlEventTouchUpInside];
    [root addArrangedSubview:browseBtn];

    [self refreshStatus];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshStatus];
}

- (void)onRefresh {
    [self refreshStatus];
}

- (UIView *)buildSlotCardForSlot:(NSString *)slot {
    UIStackView *st = nil;
    UIView *card = MKCard(&st, 10, UIEdgeInsetsMake(16, 16, 16, 16));

    UIView *headRow = [[UIView alloc] init];
    headRow.translatesAutoresizingMaskIntoConstraints = NO;
    [headRow.heightAnchor constraintEqualToConstant:32].active = YES;

    UIColor *slotTint = [slot isEqualToString:@"1"] ? CBNBlue() : CBNPurple();
    UILabel *badge = MKLabel([NSString stringWithFormat:@"卡 %@", slot], 14, UIFontWeightSemibold, slotTint);
    badge.backgroundColor = [slotTint colorWithAlphaComponent:0.12];
    badge.textAlignment = NSTextAlignmentCenter;
    badge.layer.cornerRadius = 9;
    badge.layer.borderWidth = 0.8;
    badge.layer.borderColor = [slotTint colorWithAlphaComponent:0.35].CGColor;
    badge.clipsToBounds = YES;
    badge.translatesAutoresizingMaskIntoConstraints = NO;
    [badge.widthAnchor constraintEqualToConstant:46].active = YES;
    [badge.heightAnchor constraintEqualToConstant:26].active = YES;

    UILabel *titleL = MKLabel(@"识别中…", 19, UIFontWeightBold, CBNInk());
    self.slotTitleLabels[slot] = titleL;
    [headRow addSubview:badge];
    [headRow addSubview:titleL];
    [NSLayoutConstraint activateConstraints:@[
        [badge.leadingAnchor constraintEqualToAnchor:headRow.leadingAnchor],
        [badge.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [titleL.leadingAnchor constraintEqualToAnchor:badge.trailingAnchor constant:10],
        [titleL.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [titleL.trailingAnchor constraintLessThanOrEqualToAnchor:headRow.trailingAnchor]
    ]];
    [st addArrangedSubview:headRow];

    UILabel *subL = MKLabel(@"SIM 识别码：读取中…", 12, UIFontWeightRegular, CBNSub());
    self.slotSubLabels[slot] = subL;
    [st addArrangedSubview:subL];

    UIButton *choose = MKBtn(@"自动识别中…（点此指定运营商）", [UIColor colorWithRed:0.30 green:0.58 blue:0.98 alpha:0.12], CBNBlue(), 9);
    choose.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    [choose.heightAnchor constraintEqualToConstant:34].active = YES;
    choose.tag = [slot isEqualToString:@"1"] ? 21 : 22;
    [choose addTarget:self action:@selector(onChooseSlotCarrierTapped:) forControlEvents:UIControlEventTouchUpInside];
    self.slotChooseButtons[slot] = choose;
    [st addArrangedSubview:choose];

    UILabel *statusL = MKLabel(@"配置状态：查询中…", 14, UIFontWeightSemibold, CBNSub());
    self.slotStatusLabels[slot] = statusL;
    [st addArrangedSubview:statusL];

    UIStackView *plistStack = [[UIStackView alloc] init];
    plistStack.axis = UILayoutConstraintAxisVertical;
    plistStack.spacing = 6;
    self.slotProfileStacks[slot] = plistStack;
    [st addArrangedSubview:plistStack];

    UIStackView *btnRow = [[UIStackView alloc] init];
    btnRow.axis = UILayoutConstraintAxisVertical;
    btnRow.spacing = 10;
    btnRow.distribution = UIStackViewDistributionFillEqually;
    btnRow.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *lock = MKBtn([NSString stringWithFormat:@"锁定卡 %@", slot], CBNBlue(), [UIColor whiteColor], 10);
    lock.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    [lock.heightAnchor constraintEqualToConstant:42].active = YES;
    lock.tag = [slot isEqualToString:@"1"] ? 1 : 2;
    [lock addTarget:self action:@selector(onLockSlotTapped:) forControlEvents:UIControlEventTouchUpInside];
    self.slotLockButtons[slot] = lock;

    UIButton *restore = MKBtn([NSString stringWithFormat:@"恢复卡 %@", slot], [UIColor whiteColor], CBNInk(), 10);
    restore.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    [restore.heightAnchor constraintEqualToConstant:42].active = YES;
    restore.tag = [slot isEqualToString:@"1"] ? 11 : 12;
    [restore addTarget:self action:@selector(onRestoreSlotTapped:) forControlEvents:UIControlEventTouchUpInside];

    [btnRow addArrangedSubview:lock];
    [btnRow addArrangedSubview:restore];
    [st addArrangedSubview:btnRow];
    return card;
}

- (NSString *)selectedCarrierTypeForSlot:(NSString *)slot {
    return self.slotCarrierTypes[slot] ?: @"";
}

- (void)refreshStatus {
    if (self.busy) return;
    NSString *c1 = [self selectedCarrierTypeForSlot:@"1"];
    NSString *c2 = [self selectedCarrierTypeForSlot:@"2"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        StandaloneEngine *eng = [StandaloneEngine sharedEngine];
        NSDictionary *detected = [eng ipccAutoDetectSlots];
        NSDictionary *s1 = [eng ipccSlotStatusForSlot:@"1" carrierType:c1];
        NSDictionary *s2 = [eng ipccSlotStatusForSlot:@"2" carrierType:c2];
        NSDictionary *st = [eng ipccLockStatus];
        dispatch_async(dispatch_get_main_queue(), ^{
            [self applyOverview:st];
            [self applySlotStatus:s1 forSlot:@"1" detected:detected[@"1"]];
            [self applySlotStatus:s2 forSlot:@"2" detected:detected[@"2"]];
            self.unlockButton.enabled = !self.busy && [st[@"overlayLocked"] boolValue];
        });
    });
}

- (void)onChooseSlotCarrierTapped:(UIButton *)sender {
    if (self.busy) return;
    NSString *slot = (sender.tag == 21) ? @"1" : @"2";
    NSString *cur = [self selectedCarrierTypeForSlot:slot];
    NSString *autoTitle = @"自动识别（跟随 SIM / 系统软链）";
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"卡 %@ 填入运营商", slot]
                                                              message:@"自动识别结果会填到本卡；若识别不到或识别不准，手动选择后点「锁定卡 X」即可只锁这张卡。"
                                                       preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *pairs = @[
        @[@"中国移动", @"cmcc"],
        @[@"中国联通", @"unicom"],
        @[@"中国电信", @"telecom"],
        @[@"中国广电", @"cbn"]
    ];
    [a addAction:[UIAlertAction actionWithTitle:(cur.length ? autoTitle : [autoTitle stringByAppendingString:@"  ✓"])
                                       style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
        self.slotCarrierTypes[slot] = @"";
        [[NSUserDefaults standardUserDefaults] setObject:@"" forKey:[NSString stringWithFormat:@"ipcc_slot_carrier_%@", slot]];
        [[NSUserDefaults standardUserDefaults] synchronize];
        [self refreshStatus];
    }]];
    for (NSArray *p in pairs) {
        NSString *name = p[0], *val = p[1];
        NSString *display = [cur isEqualToString:val] ? [NSString stringWithFormat:@"%@  ✓", name] : name;
        [a addAction:[UIAlertAction actionWithTitle:display style:UIAlertActionStyleDefault handler:^(UIAlertAction * _Nonnull action) {
            self.slotCarrierTypes[slot] = val;
            [[NSUserDefaults standardUserDefaults] setObject:val forKey:[NSString stringWithFormat:@"ipcc_slot_carrier_%@", slot]];
            [[NSUserDefaults standardUserDefaults] synchronize];
            [self refreshStatus];
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView = sender;
    a.popoverPresentationController.sourceRect = sender.bounds;
    [self presentViewController:a animated:YES completion:nil];
}

- (void)applyOverview:(NSDictionary *)st {
    NSArray *profiles = st[@"profiles"] ?: @[];
    BOOL locked = [st[@"overlayLocked"] boolValue];
    NSInteger matched = [st[@"matchedCount"] integerValue];
    self.statusLabel.text = [NSString stringWithFormat:@"共扫描到 %lu 份 Overlay 配置 · IMS 归属域已匹配 %ld 份 · 目录%@",
                             (unsigned long)profiles.count, (long)matched, locked ? @"已锁定（0555 + uchg）" : @"未锁定"];
    self.statusLabel.textColor = locked ? CBNGreen() : CBNSub();
}

- (void)applySlotStatus:(NSDictionary *)st forSlot:(NSString *)slot detected:(NSDictionary *)det {
    if (![st isKindOfClass:[NSDictionary class]]) return;
    NSString *title = st[@"carrierTitle"] ?: @"未识别";
    NSString *sim = st[@"simMccmnc"] ?: @"";
    NSString *link = st[@"linkMccmnc"] ?: @"";
    NSString *sysName = st[@"carrierName"] ?: @"";
    NSString *source = st[@"detectSource"] ?: @"";
    NSString *forced = st[@"forcedType"] ?: @"";
    ((UILabel *)self.slotTitleLabels[slot]).text = title;

    NSMutableString *sub = [NSMutableString string];
    if (source.length) [sub appendFormat:@"来源：%@", source];
    if (sim.length) [sub appendFormat:@" · SIM %@", sim];
    else if (link.length) [sub appendFormat:@" · 软链 %@", link];
    if (sysName.length && ![sysName isEqualToString:title]) {
        [sub appendFormat:@" · 系统显示 %@", sysName];
    }
    ((UILabel *)self.slotSubLabels[slot]).text = sub.length ? sub : @"未读到 SIM / 软链信息，请点下方按钮手动指定运营商";

    UIButton *choose = self.slotChooseButtons[slot];
    NSString *autoName = (det && [det[@"carrierType"] length]) ? det[@"carrierTitle"] : @"未识别";
    if (forced.length) {
        [choose setTitle:[NSString stringWithFormat:@"已填到卡 %@：%@（手动指定）· 点此更改", slot, title]
                forState:UIControlStateNormal];
    } else if ([det[@"carrierType"] length]) {
        [choose setTitle:[NSString stringWithFormat:@"已填到卡 %@：%@（自动识别）· 点此更改", slot, autoName]
                forState:UIControlStateNormal];
    } else {
        [choose setTitle:[NSString stringWithFormat:@"卡 %@ 未识别 · 点此手动指定运营商", slot]
                forState:UIControlStateNormal];
    }

    NSArray *profiles = st[@"profiles"] ?: @[];
    NSInteger matched = [st[@"matchedCount"] integerValue];
    BOOL locked = [st[@"overlayLocked"] boolValue];
    UILabel *statusL = (UILabel *)self.slotStatusLabels[slot];
    if (!profiles.count) {
        statusL.text = @"○ 未找到该卡对应的 Overlay 配置";
        statusL.textColor = CBNSub();
    } else if (matched == (NSInteger)profiles.count && locked) {
        statusL.text = [NSString stringWithFormat:@"● 已锁定 · %lu 份配置已写入 IMS 归属域", (unsigned long)profiles.count];
        statusL.textColor = CBNGreen();
    } else {
        statusL.text = [NSString stringWithFormat:@"○ 待锁定 · IMS 归属域已匹配 %ld/%lu 份 · 目录%@",
                        (long)matched, (unsigned long)profiles.count, locked ? @"已锁定" : @"未锁定"];
        statusL.textColor = [UIColor colorWithRed:0.85 green:0.50 blue:0.06 alpha:1.0];
    }

    UIStackView *ps = self.slotProfileStacks[slot];
    for (UIView *v in ps.arrangedSubviews) {
        [ps removeArrangedSubview:v];
        [v removeFromSuperview];
    }
    for (NSDictionary *p in profiles) {
        BOOL ok = [p[@"matched"] boolValue];
        NSString *line = [NSString stringWithFormat:@"%@\nMNC %@ · 归属域 %@%@",
                          p[@"fileName"], p[@"mnc"], p[@"domain"], ok ? @"  ✓ 已写入" : @"  · 待写入"];
        UILabel *l = MKLabel(line, 12, UIFontWeightRegular, ok ? CBNGreen() : CBNInk());
        [ps addArrangedSubview:l];
    }
}

- (void)setBusy:(BOOL)busy title:(NSString *)title {
    [self.lockButton setTitle:(busy ? @"正在执行全自动锁定…" : title) forState:UIControlStateNormal];
    self.lockButton.enabled = !busy;
    self.unlockButton.enabled = !busy;
    for (NSString *slot in @[@"1", @"2"]) {
        ((UIButton *)self.slotLockButtons[slot]).enabled = !busy;
        ((UIButton *)self.slotChooseButtons[slot]).enabled = !busy;
    }
}

- (void)onLockSlotTapped:(UIButton *)sender {
    if (self.busy) return;
    NSString *slot = (sender.tag == 1) ? @"1" : @"2";
    self.busy = YES;
    [self setBusy:YES title:@"一键锁定双卡 IPCC"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *err = nil;
        StandaloneEngine *eng = [StandaloneEngine sharedEngine];
        NSString *type = [self selectedCarrierTypeForSlot:slot];
        BOOL ok = [eng lockIPCCForSlot:slot carrierType:type error:&err];
        NSString *carrier = type.length ? [eng carrierTitleForType:type] : @"";
        dispatch_async(dispatch_get_main_queue(), ^{
            self.busy = NO;
            [self setBusy:NO title:@"一键锁定双卡 IPCC"];
            [self refreshStatus];
            [self showAlert:(ok ? [NSString stringWithFormat:@"卡 %@ 锁定完成", slot]
                                : [NSString stringWithFormat:@"卡 %@ 锁定失败", slot])
                        msg:(ok ? [NSString stringWithFormat:@"本次只写入卡 %@（%@）对应运营商的 Overlay 配置，另一张卡的配置未被改写；目录已锁定。\n请手动关机再开机生效；如需操作卡贴菜单或恢复配置，请先点「解锁目录」。", slot, carrier.length ? carrier : @"自动识别"]
                             : (err.localizedDescription ?: @"未知错误"))];
        });
    });
}

- (void)onRestoreSlotTapped:(UIButton *)sender {
    if (self.busy) return;
    NSString *slot = (sender.tag == 11) ? @"1" : @"2";
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"恢复卡 %@ 默认", slot]
                                                                     message:[NSString stringWithFormat:@"将清除卡 %@ 对应配置里全自动写入的 IMS 注册代码（优先按最近备份原样还原），并解锁 Overlay 目录。确定继续？", slot]
                                                              preferredStyle:UIAlertControllerStyleAlert];
    [confirm addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [confirm addAction:[UIAlertAction actionWithTitle:@"确定恢复" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        self.busy = YES;
        [self setBusy:YES title:@"一键锁定双卡 IPCC"];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSError *err = nil;
            NSString *type = [self selectedCarrierTypeForSlot:slot];
            BOOL ok = [[StandaloneEngine sharedEngine] restoreDefaultIPCCForSlot:slot carrierType:type error:&err];
            dispatch_async(dispatch_get_main_queue(), ^{
                self.busy = NO;
                [self setBusy:NO title:@"一键锁定双卡 IPCC"];
                [self showAlert:(ok ? [NSString stringWithFormat:@"卡 %@ 已恢复默认", slot]
                                    : [NSString stringWithFormat:@"卡 %@ 恢复失败", slot])
                            msg:(ok ? [NSString stringWithFormat:@"卡 %@ 自动写入的 IMS 注册代码已清除，Overlay 目录已解锁。如需生效请手动关机再开机。", slot]
                                 : (err.localizedDescription ?: @"未知错误"))];
                [self refreshStatus];
            });
        });
    }]];
    [self presentViewController:confirm animated:YES completion:nil];
}

- (void)onLockTapped {
    if (self.busy) return;
    self.busy = YES;
    [self setBusy:YES title:@"一键锁定双卡 IPCC"];
    NSString *c1 = [self selectedCarrierTypeForSlot:@"1"];
    NSString *c2 = [self selectedCarrierTypeForSlot:@"2"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        StandaloneEngine *eng = [StandaloneEngine sharedEngine];
        NSError *e1 = nil, *e2 = nil;
        BOOL ok1 = [eng lockIPCCForSlot:@"1" carrierType:c1 error:&e1];
        BOOL ok2 = [eng lockIPCCForSlot:@"2" carrierType:c2 error:&e2];
        dispatch_async(dispatch_get_main_queue(), ^{
            self.busy = NO;
            [self setBusy:NO title:@"一键锁定双卡 IPCC"];
            NSString *msg = [NSString stringWithFormat:@"卡 1：%@%@\n卡 2：%@%@\n\n请手动关机再开机生效；如需操作卡贴菜单或恢复配置，请先点「解锁目录」。",
                             ok1 ? @"已按填入运营商锁定" : @"未锁定", ok1 ? @"" : [NSString stringWithFormat:@"（%@）", e1.localizedDescription ?: @"未知错误"],
                             ok2 ? @"已按填入运营商锁定" : @"未锁定", ok2 ? @"" : [NSString stringWithFormat:@"（%@）", e2.localizedDescription ?: @"未知错误"]];
            [self showAlert:(ok1 && ok2 ? @"双卡锁定完成" : @"双卡锁定结果") msg:msg];
            [self refreshStatus];
        });
    });
}

- (void)onUnlockTapped {
    if (self.busy) return;
    self.busy = YES;
    [self setBusy:YES title:@"一键锁定双卡 IPCC"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *err = nil;
        BOOL ok = [[StandaloneEngine sharedEngine] unlockIPCCWithError:&err];
        dispatch_async(dispatch_get_main_queue(), ^{
            self.busy = NO;
            [self setBusy:NO title:@"一键锁定双卡 IPCC"];
            [self showAlert:(ok ? @"已解锁" : @"解锁失败") msg:(ok ? @"Overlay 目录已恢复可写，现在可以使用卡贴菜单或恢复配置。" : (err.localizedDescription ?: @"未知错误"))];
            [self refreshStatus];
        });
    });
}

- (void)onRestoreDefaultTapped {
    if (self.busy) return;
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:@"恢复默认"
                                                                     message:@"将清除全自动写入的 IMS 注册代码（优先按最近一次备份原样还原，无备份则仅删除自动写入的三项），并解锁 Overlay 目录。确定继续？"
                                                              preferredStyle:UIAlertControllerStyleAlert];
    [confirm addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [confirm addAction:[UIAlertAction actionWithTitle:@"确定恢复" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _Nonnull action) {
        self.busy = YES;
        [self setBusy:YES title:@"一键锁定双卡 IPCC"];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            StandaloneEngine *eng = [StandaloneEngine sharedEngine];
            NSError *e1 = nil, *e2 = nil;
            BOOL ok1 = [eng restoreDefaultIPCCForSlot:@"1" carrierType:[self selectedCarrierTypeForSlot:@"1"] error:&e1];
            BOOL ok2 = [eng restoreDefaultIPCCForSlot:@"2" carrierType:[self selectedCarrierTypeForSlot:@"2"] error:&e2];
            dispatch_async(dispatch_get_main_queue(), ^{
                self.busy = NO;
                [self setBusy:NO title:@"一键锁定双卡 IPCC"];
                [self showAlert:@"恢复默认结果"
                            msg:[NSString stringWithFormat:@"卡 1：%@\n卡 2：%@\n\nOverlay 目录已解锁。如需生效请手动关机再开机。",
                                 ok1 ? @"已恢复" : [NSString stringWithFormat:@"未恢复（%@）", e1.localizedDescription ?: @"无匹配配置"],
                                 ok2 ? @"已恢复" : [NSString stringWithFormat:@"未恢复（%@）", e2.localizedDescription ?: @"无匹配配置"]]];
                [self refreshStatus];
            });
        });
    }]];
    [self presentViewController:confirm animated:YES completion:nil];
}

- (void)onBrowseTapped {
    [self.navigationController pushViewController:[[IPCCFileBrowserViewController alloc] initWithPath:nil] animated:YES];
}

- (void)showAlert:(NSString *)title msg:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

@end

#pragma mark - 内置一键测速（基于 Cloudflare 公共测速节点，无需第三方库）


@implementation CBNSpeedTester

+ (void)startWithProgress:(void (^)(NSString *stage))onStage
               completion:(void (^)(double downMbps, double upMbps, double latencyMs, NSString *error))completion {
    NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration ephemeralSessionConfiguration];
    cfg.timeoutIntervalForRequest = 20.0;
    cfg.timeoutIntervalForResource = 35.0;
    cfg.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
    cfg.HTTPMaximumConnectionsPerHost = 1;
    NSURLSession *session = [NSURLSession sessionWithConfiguration:cfg];

    __block double gLatency = 0, gDown = 0, gUp = 0;
    NSMutableArray<NSString *> *errors = [NSMutableArray array];
    void (^done)(void) = ^{
        [session finishTasksAndInvalidate];
        NSString *err = nil;
        if (gDown <= 0 && gUp <= 0) {
            err = [NSString stringWithFormat:@"测速节点暂时无法连接（%@），请检查当前网络后重试",
                   errors.count ? [errors componentsJoinedByString:@"；"] : @"无响应"];
        }
        if (completion) completion(gDown, gUp, gLatency, err);
    };

    NSURL *pingURL = [NSURL URLWithString:@"https://speed.cloudflare.com/__down?bytes=0"];
    NSURL *downURL = [NSURL URLWithString:@"https://speed.cloudflare.com/__down?bytes=10485760"];
    NSURL *upURL   = [NSURL URLWithString:@"https://speed.cloudflare.com/__up"];

    if (onStage) onStage(@"① 测试延迟…");
    CFAbsoluteTime tPing = CFAbsoluteTimeGetCurrent();
    NSURLSessionDataTask *pingTask = [session dataTaskWithRequest:
        [NSURLRequest requestWithURL:pingURL cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:12]
        completionHandler:^(NSData * _Nullable data, NSURLResponse * _Nullable resp, NSError * _Nullable error) {
        (void)data; (void)resp;
        double dt = CFAbsoluteTimeGetCurrent() - tPing;
        if (!error && dt > 0) gLatency = dt * 1000.0;
        else [errors addObject:@"延迟探测失败"];

        if (onStage) onStage(@"② 测试下载速度…");
        CFAbsoluteTime tDown = CFAbsoluteTimeGetCurrent();
        NSURLSessionDataTask *downTask = [session dataTaskWithRequest:
            [NSURLRequest requestWithURL:downURL cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:25]
            completionHandler:^(NSData * _Nullable data, NSURLResponse * _Nullable resp, NSError * _Nullable error) {
            (void)resp;
            double dtDown = CFAbsoluteTimeGetCurrent() - tDown;
            NSUInteger bytes = data.length;
            if (!error && bytes > 0 && dtDown > 0.001) {
                gDown = (double)bytes * 8.0 / dtDown / 1000000.0;
            } else {
                [errors addObject:error.localizedDescription ?: @"下载测试失败"];
            }

            if (onStage) onStage(@"③ 测试上传速度…");
            NSMutableData *payload = [NSMutableData dataWithLength:5 * 1024 * 1024];
            arc4random_buf(payload.mutableBytes, payload.length);
            NSMutableURLRequest *upReq = [NSMutableURLRequest requestWithURL:upURL
                                                                cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                                            timeoutInterval:25];
            upReq.HTTPMethod = @"POST";
            [upReq setValue:@"application/octet-stream" forHTTPHeaderField:@"Content-Type"];
            CFAbsoluteTime tUp = CFAbsoluteTimeGetCurrent();
            NSURLSessionUploadTask *upTask = [session uploadTaskWithRequest:upReq fromData:payload
                completionHandler:^(NSData * _Nullable data, NSURLResponse * _Nullable resp, NSError * _Nullable error) {
                (void)data; (void)resp;
                double dtUp = CFAbsoluteTimeGetCurrent() - tUp;
                if (!error && dtUp > 0.001) {
                    gUp = (double)payload.length * 8.0 / dtUp / 1000000.0;
                } else {
                    [errors addObject:error.localizedDescription ?: @"上传测试失败"];
                }
                done();
            }];
            [upTask resume];
        }];
        [downTask resume];
    }];
    [pingTask resume];
}

@end

#pragma mark - 主界面

