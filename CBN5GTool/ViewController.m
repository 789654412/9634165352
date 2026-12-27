#import "ViewController.h"
#import "StandaloneEngine.h"
#import "CBNTrace.h"
#import "CBNLicense.h"
#import <QuartzCore/QuartzCore.h>

#pragma mark - 玻璃视觉基础

static UIColor *CBNBlue(void)      { return [UIColor colorWithRed:0.04 green:0.43 blue:0.95 alpha:1.0]; }
static UIColor *CBNBg(void)        { return [UIColor colorWithRed:0.93 green:0.95 blue:0.99 alpha:1.0]; }
static UIColor *CBNInk(void)       { return [UIColor colorWithRed:0.10 green:0.12 blue:0.16 alpha:1.0]; }
static UIColor *CBNSub(void)       { return [UIColor colorWithRed:0.40 green:0.44 blue:0.51 alpha:1.0]; }
static UIColor *CBNGreen(void)     { return [UIColor colorWithRed:0.10 green:0.58 blue:0.30 alpha:1.0]; }

// iOS 26 上运行时优先使用系统液态玻璃 UIGlassEffect；旧系统回退到超薄材质毛玻璃（无需新 SDK 编译符号）
static BOOL CBNGlassIsLiquid(void) {
    return NSClassFromString(@"UIGlassEffect") != nil;
}

static UIVisualEffect *CBNGlassEffect(void) {
    Class glassCls = NSClassFromString(@"UIGlassEffect");
    if (glassCls) {
        SEL effSel = NSSelectorFromString(@"effect");
        if ([glassCls respondsToSelector:effSel]) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
            id eff = [glassCls performSelector:effSel];
#pragma clang diagnostic pop
            if ([eff isKindOfClass:[UIVisualEffect class]]) return (UIVisualEffect *)eff;
        }
    }
    return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialLight];
}

static BOOL CBNColorIsBlue(UIColor *c) {
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![c getRed:&r green:&g blue:&b alpha:&a]) return NO;
    return (b > 0.7 && r < 0.3);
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
            (id)[UIColor colorWithRed:0.91 green:0.95 blue:1.00 alpha:1].CGColor,
            (id)[UIColor colorWithRed:0.97 green:0.94 blue:1.00 alpha:1].CGColor,
            (id)[UIColor colorWithRed:0.90 green:0.98 blue:0.98 alpha:1].CGColor
        ];
        _baseLayer.startPoint = CGPointMake(0, 0);
        _baseLayer.endPoint = CGPointMake(1, 1);
        [self.layer insertSublayer:_baseLayer atIndex:0];

        NSArray *palettes = @[
            @[(id)[UIColor colorWithRed:0.42 green:0.68 blue:1.00 alpha:0.50].CGColor,
              (id)[UIColor colorWithRed:0.42 green:0.68 blue:1.00 alpha:0.00].CGColor],
            @[(id)[UIColor colorWithRed:0.76 green:0.58 blue:1.00 alpha:0.40].CGColor,
              (id)[UIColor colorWithRed:0.76 green:0.58 blue:1.00 alpha:0.00].CGColor],
            @[(id)[UIColor colorWithRed:0.36 green:0.88 blue:0.86 alpha:0.36].CGColor,
              (id)[UIColor colorWithRed:0.36 green:0.88 blue:0.86 alpha:0.00].CGColor]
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

    UIBlurEffect *barBlur = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialLight];
    UINavigationBarAppearance *navApp = [[UINavigationBarAppearance alloc] init];
    [navApp configureWithDefaultBackground];
    navApp.backgroundEffect = barBlur;
    navApp.backgroundColor = [UIColor colorWithWhite:1.0 alpha:CBNGlassIsLiquid() ? 0.20 : 0.45];
    navApp.shadowColor = [UIColor clearColor];
    navApp.titleTextAttributes = @{ NSForegroundColorAttributeName: CBNInk() };
    navApp.largeTitleTextAttributes = @{ NSForegroundColorAttributeName: CBNInk() };
    [UINavigationBar appearance].standardAppearance = navApp;
    [UINavigationBar appearance].scrollEdgeAppearance = navApp;
    [UINavigationBar appearance].compactAppearance = navApp;
    [UINavigationBar appearance].tintColor = CBNBlue();

    UITabBarAppearance *tabApp = [[UITabBarAppearance alloc] init];
    [tabApp configureWithDefaultBackground];
    tabApp.backgroundEffect = barBlur;
    tabApp.backgroundColor = [UIColor colorWithWhite:1.0 alpha:CBNGlassIsLiquid() ? 0.20 : 0.45];
    tabApp.shadowColor = [UIColor clearColor];
    [UITabBar appearance].standardAppearance = tabApp;
    [UITabBar appearance].scrollEdgeAppearance = tabApp;
    [UITabBar appearance].tintColor = CBNBlue();
}

static void CBNFill(UIView *sub, UIView *superView) {
    [NSLayoutConstraint activateConstraints:@[
        [sub.topAnchor constraintEqualToAnchor:superView.topAnchor],
        [sub.bottomAnchor constraintEqualToAnchor:superView.bottomAnchor],
        [sub.leadingAnchor constraintEqualToAnchor:superView.leadingAnchor],
        [sub.trailingAnchor constraintEqualToAnchor:superView.trailingAnchor]
    ]];
}

static UILabel *MKLabel(NSString *text, CGFloat size, UIFontWeight weight, UIColor *color) {
    UILabel *l = [[UILabel alloc] init];
    l.text = text;
    l.font = [UIFont systemFontOfSize:size weight:weight];
    l.textColor = color;
    l.numberOfLines = 0;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    return l;
}

// 玻璃卡片：外容器负责柔和投影，内层 UIVisualEffectView 负责材质与高光边
static UIView *MKCard(UIStackView **outStack, CGFloat spacing, UIEdgeInsets insets) {
    UIView *card = [[UIView alloc] init];
    card.backgroundColor = [UIColor clearColor];
    card.layer.cornerRadius = 22.0;
    card.layer.shadowColor = [UIColor colorWithRed:0.18 green:0.28 blue:0.48 alpha:0.13].CGColor;
    card.layer.shadowOffset = CGSizeMake(0, 8);
    card.layer.shadowRadius = 20.0;
    card.layer.shadowOpacity = 1.0;
    card.translatesAutoresizingMaskIntoConstraints = NO;

    UIVisualEffectView *glass = [[UIVisualEffectView alloc] initWithEffect:CBNGlassEffect()];
    glass.layer.cornerRadius = 22.0;
    glass.layer.masksToBounds = YES;
    glass.layer.borderWidth = 1.0;
    glass.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:CBNGlassIsLiquid() ? 0.55 : 0.78].CGColor;
    glass.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:glass];
    CBNFill(glass, card);

    UIView *sheen = [[UIView alloc] init];
    sheen.backgroundColor = [UIColor colorWithWhite:1.0 alpha:CBNGlassIsLiquid() ? 0.10 : 0.34];
    sheen.translatesAutoresizingMaskIntoConstraints = NO;
    [glass.contentView addSubview:sheen];
    CBNFill(sheen, glass.contentView);

    UIStackView *st = [[UIStackView alloc] init];
    st.axis = UILayoutConstraintAxisVertical;
    st.spacing = spacing;
    st.alignment = UIStackViewAlignmentFill;
    st.layoutMargins = insets;
    st.layoutMarginsRelativeArrangement = YES;
    st.translatesAutoresizingMaskIntoConstraints = NO;
    [glass.contentView addSubview:st];
    CBNFill(st, glass.contentView);
    if (outStack) *outStack = st;
    return card;
}

// 玻璃按钮：主按钮为蓝色通透玻璃，其余为白色通透玻璃
static UIButton *MKBtn(NSString *title, UIColor *bg, UIColor *fg, CGFloat radius) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:fg forState:UIControlStateNormal];
    [b setTitleColor:[fg colorWithAlphaComponent:0.45] forState:UIControlStateHighlighted];
    [b setTitleColor:[fg colorWithAlphaComponent:0.40] forState:UIControlStateDisabled];
    b.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    b.backgroundColor = [UIColor clearColor];
    b.layer.cornerRadius = radius;
    b.layer.borderWidth = 1.0;
    b.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:CBNGlassIsLiquid() ? 0.55 : 0.80].CGColor;
    b.layer.shadowColor = [UIColor colorWithRed:0.18 green:0.28 blue:0.48 alpha:0.10].CGColor;
    b.layer.shadowOffset = CGSizeMake(0, 4);
    b.layer.shadowRadius = 12.0;
    b.layer.shadowOpacity = 1.0;
    b.translatesAutoresizingMaskIntoConstraints = NO;

    BOOL primary = CBNColorIsBlue(bg);
    UIVisualEffectView *glass = [[UIVisualEffectView alloc] initWithEffect:CBNGlassEffect()];
    glass.userInteractionEnabled = NO;
    glass.layer.cornerRadius = radius;
    glass.layer.masksToBounds = YES;
    glass.translatesAutoresizingMaskIntoConstraints = NO;
    [b insertSubview:glass atIndex:0];
    CBNFill(glass, b);

    UIView *tint = [[UIView alloc] init];
    tint.backgroundColor = primary
        ? [UIColor colorWithRed:0.04 green:0.43 blue:0.95 alpha:CBNGlassIsLiquid() ? 0.76 : 0.86]
        : [UIColor colorWithWhite:1.0 alpha:CBNGlassIsLiquid() ? 0.12 : 0.42];
    tint.userInteractionEnabled = NO;
    [glass.contentView addSubview:tint];
    CBNFill(tint, glass.contentView);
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
    self.navigationController.navigationBar.tintColor = CBNBlue();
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

#pragma mark - 文本详情页（问题指南）

@interface TextDetailViewController : UIViewController
- (instancetype)initWithTitle:(NSString *)title reportText:(NSString *)reportText;
@end

@implementation TextDetailViewController {
    NSString *_contentText;
}
- (instancetype)initWithTitle:(NSString *)title reportText:(NSString *)reportText {
    self = [super init];
    if (self) { self.title = title; _contentText = reportText ?: @""; }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(onShare)];
    UITextView *tv = [[UITextView alloc] init];
    tv.editable = NO;
    tv.textContainerInset = UIEdgeInsetsMake(18, 16, 28, 16);
    tv.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:tv];
    [NSLayoutConstraint activateConstraints:@[
        [tv.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [tv.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [tv.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [tv.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];

    NSMutableAttributedString *attr = [[NSMutableAttributedString alloc] init];
    UIFont *titleF = [UIFont systemFontOfSize:18 weight:UIFontWeightBold];
    UIFont *headF  = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    UIFont *bodyF  = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
    for (NSString *line in [_contentText componentsSeparatedByString:@"\n"]) {
        NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
        ps.lineSpacing = 4;
        if ([line hasPrefix:@"# "]) {
            ps.paragraphSpacingBefore = 6; ps.paragraphSpacing = 10;
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[line substringFromIndex:2] attributes:@{NSFontAttributeName: titleF, NSForegroundColorAttributeName: CBNBlue(), NSParagraphStyleAttributeName: ps}]];
        } else if ([line hasPrefix:@"## "]) {
            ps.paragraphSpacingBefore = 14; ps.paragraphSpacing = 6;
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[line substringFromIndex:3] attributes:@{NSFontAttributeName: headF, NSForegroundColorAttributeName: CBNInk(), NSParagraphStyleAttributeName: ps}]];
        } else {
            ps.paragraphSpacing = 4;
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[line stringByAppendingString:@"\n"] attributes:@{NSFontAttributeName: bodyF, NSForegroundColorAttributeName: [UIColor colorWithRed:0.22 green:0.24 blue:0.29 alpha:1], NSParagraphStyleAttributeName: ps}]];
        }
    }
    tv.attributedText = attr;
}
- (void)onShare {
    UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[_contentText ?: @""] applicationActivities:nil];
    av.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    [self presentViewController:av animated:YES completion:nil];
}
@end

#pragma mark - 日志页（支持电脑数据线拉取说明与明文体检）

@interface LogsViewController : UIViewController
@end
@implementation LogsViewController {
    UITextView *_tv;
    UISegmentedControl *_seg;
    UILabel *_metaLabel;
    NSTimer *_timer;
    NSArray<NSDictionary *> *_sources;
    NSString *_lastShownText;
    BOOL _busyDiag;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"运行日志";
    self.view.backgroundColor = [UIColor clearColor]; // 透出 window 玻璃光晕背景
    _sources = @[
        @{@"title": @"执行日志（engine_log.txt，电脑拉取主文件）", @"file": @"engine_log.txt"},
        @{@"title": @"深度体检（deep_diag_latest.txt）", @"file": @"deep_diag_latest.txt"},
        @{@"title": @"本次启动轨迹（boot_trace.log）", @"file": @"boot_trace.log"},
        @{@"title": @"上次启动轨迹（boot_trace_prev.log）", @"file": @"boot_trace_prev.log"},
        @{@"title": @"异常记录（exception_last.txt）", @"file": @"exception_last.txt"}
    ];

    UIView *topWrap = [[UIView alloc] init];
    topWrap.backgroundColor = [UIColor clearColor];
    topWrap.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:topWrap];

    _seg = [[UISegmentedControl alloc] initWithItems:@[@"执行", @"体检", @"本次", @"上次", @"异常"]];
    _seg.selectedSegmentIndex = 0;
    [_seg addTarget:self action:@selector(onSegChanged) forControlEvents:UIControlEventValueChanged];
    _seg.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *usbTip = MKLabel(@"🔌 数据线调试：手机插电脑并保持本 App 在前台，电脑即可直接读取本 App 目录下的 engine_log.txt（也可读取我下发指令后的 result.json）。", 12, UIFontWeightRegular, CBNSub());
    _metaLabel = MKLabel(@"", 12, UIFontWeightMedium, CBNSub());
    _metaLabel.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *bRefresh = MKBtn(@"刷新", [UIColor whiteColor], CBNBlue(), 10);
    bRefresh.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    bRefresh.translatesAutoresizingMaskIntoConstraints = NO;
    [bRefresh.heightAnchor constraintEqualToConstant:36].active = YES;
    [bRefresh addTarget:self action:@selector(onRefreshBtn:) forControlEvents:UIControlEventTouchUpInside];

    UIButton *bCopy = MKBtn(@"复制", [UIColor whiteColor], CBNBlue(), 10);
    bCopy.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    bCopy.translatesAutoresizingMaskIntoConstraints = NO;
    [bCopy.heightAnchor constraintEqualToConstant:36].active = YES;
    [bCopy addTarget:self action:@selector(onCopy) forControlEvents:UIControlEventTouchUpInside];

    UIButton *bDiag = MKBtn(@"生成体检", [UIColor whiteColor], CBNBlue(), 10);
    bDiag.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    bDiag.translatesAutoresizingMaskIntoConstraints = NO;
    [bDiag.heightAnchor constraintEqualToConstant:36].active = YES;
    [bDiag addTarget:self action:@selector(onRunDeepDiag) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[bRefresh, bCopy, bDiag]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.distribution = UIStackViewDistributionFillEqually;
    row.spacing = 10;
    row.translatesAutoresizingMaskIntoConstraints = NO;

    for (UIView *v in @[ _seg, usbTip, _metaLabel, row ]) [topWrap addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
        [topWrap.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [topWrap.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [topWrap.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_seg.topAnchor constraintEqualToAnchor:topWrap.topAnchor constant:10],
        [_seg.leadingAnchor constraintEqualToAnchor:topWrap.leadingAnchor constant:16],
        [_seg.trailingAnchor constraintEqualToAnchor:topWrap.trailingAnchor constant:-16],
        [usbTip.topAnchor constraintEqualToAnchor:_seg.bottomAnchor constant:10],
        [usbTip.leadingAnchor constraintEqualToAnchor:topWrap.leadingAnchor constant:16],
        [usbTip.trailingAnchor constraintEqualToAnchor:topWrap.trailingAnchor constant:-16],
        [_metaLabel.topAnchor constraintEqualToAnchor:usbTip.bottomAnchor constant:8],
        [_metaLabel.leadingAnchor constraintEqualToAnchor:topWrap.leadingAnchor constant:16],
        [row.topAnchor constraintEqualToAnchor:_metaLabel.bottomAnchor constant:8],
        [row.leadingAnchor constraintEqualToAnchor:topWrap.leadingAnchor constant:16],
        [row.trailingAnchor constraintEqualToAnchor:topWrap.trailingAnchor constant:-16],
        [row.bottomAnchor constraintEqualToAnchor:topWrap.bottomAnchor constant:-10]
    ]];

    UIView *logCard = [[UIView alloc] init];
    logCard.backgroundColor = [UIColor clearColor];
    logCard.layer.cornerRadius = 18;
    logCard.layer.shadowColor = [UIColor colorWithRed:0.10 green:0.16 blue:0.28 alpha:0.20].CGColor;
    logCard.layer.shadowOffset = CGSizeMake(0, 6);
    logCard.layer.shadowRadius = 16;
    logCard.layer.shadowOpacity = 1.0;
    logCard.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:logCard];

    UIVisualEffectView *logGlass = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterialDark]];
    logGlass.layer.cornerRadius = 18;
    logGlass.layer.masksToBounds = YES;
    logGlass.layer.borderWidth = 1.0;
    logGlass.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.22].CGColor;
    logGlass.translatesAutoresizingMaskIntoConstraints = NO;
    [logCard addSubview:logGlass];
    CBNFill(logGlass, logCard);

    UIView *logTint = [[UIView alloc] init];
    logTint.backgroundColor = [UIColor colorWithRed:0.07 green:0.09 blue:0.13 alpha:0.58];
    logTint.translatesAutoresizingMaskIntoConstraints = NO;
    [logGlass.contentView addSubview:logTint];
    CBNFill(logTint, logGlass.contentView);

    _tv = [[UITextView alloc] init];
    _tv.editable = NO;
    _tv.backgroundColor = [UIColor clearColor];
    _tv.textColor = [UIColor colorWithRed:0.86 green:0.92 blue:0.88 alpha:1];
    _tv.font = [UIFont fontWithName:@"Menlo" size:11.5] ?: [UIFont systemFontOfSize:11.5];
    _tv.textContainerInset = UIEdgeInsetsMake(10, 8, 10, 8);
    _tv.translatesAutoresizingMaskIntoConstraints = NO;
    [logCard addSubview:_tv];

    [NSLayoutConstraint activateConstraints:@[
        [logCard.topAnchor constraintEqualToAnchor:topWrap.bottomAnchor constant:4],
        [logCard.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor constant:-8],
        [logCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:12],
        [logCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-12],
        [_tv.topAnchor constraintEqualToAnchor:logCard.topAnchor],
        [_tv.bottomAnchor constraintEqualToAnchor:logCard.bottomAnchor],
        [_tv.leadingAnchor constraintEqualToAnchor:logCard.leadingAnchor],
        [_tv.trailingAnchor constraintEqualToAnchor:logCard.trailingAnchor]
    ]];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadCurrentLog];
    [_timer invalidate];
    __weak typeof(self) ws = self;
    _timer = [NSTimer scheduledTimerWithTimeInterval:1.5 repeats:YES block:^(NSTimer * _) {
        LogsViewController *s = ws;
        if (!s || s->_busyDiag) return;
        [s reloadCurrentLog];
    }];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_timer invalidate]; _timer = nil;
}
- (void)dealloc { [_timer invalidate]; }
- (void)onSegChanged { _lastShownText = nil; [self reloadCurrentLog]; }
- (void)onRefreshBtn:(id)sender { [self reloadCurrentLog]; }
- (void)reloadCurrentLog {
    NSDictionary *src = _sources[_seg.selectedSegmentIndex];
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *path = [docs stringByAppendingPathComponent:src[@"file"]];
    NSString *txt = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] ?: @"（暂无内容，执行一次操作或点「生成体检」后这里会有记录）";
    if (![txt isEqualToString:_lastShownText]) {
        BOOL bottom = (_tv.contentOffset.y + _tv.bounds.size.height >= _tv.contentSize.height - 80) || _lastShownText == nil;
        _lastShownText = txt;
        _tv.text = txt;
        if (bottom && _tv.contentSize.height > _tv.bounds.size.height) {
            [_tv setContentOffset:CGPointMake(0, _tv.contentSize.height - _tv.bounds.size.height) animated:NO];
        }
    }
    unsigned long long sz = [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil].fileSize;
    _metaLabel.text = [NSString stringWithFormat:@"%@ · %llu KB", src[@"title"], sz / 1024];
}
- (void)onCopy {
    [UIPasteboard generalPasteboard].string = _tv.text ?: @"";
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"已复制" message:@"日志已复制到剪贴板，可直接粘贴发送。" preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)onRunDeepDiag {
    if (_busyDiag) return;
    _busyDiag = YES;
    _metaLabel.text = @"正在后台生成明文体检报告…";
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        @try { [[StandaloneEngine sharedEngine] deepDiagnosticSnapshotGrant:YES]; } @catch (__unused NSException *ex) {}
        dispatch_async(dispatch_get_main_queue(), ^{
            LogsViewController *s = ws;
            if (!s) return;
            s->_busyDiag = NO;
            s->_seg.selectedSegmentIndex = 1;
            s->_lastShownText = nil;
            [s reloadCurrentLog];
        });
    });
}
@end

#pragma mark - 单张 SIM 卡视图模型

@interface SimCardBox : NSObject
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *changeBtn;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *subStatusLabel;
@property (nonatomic, strong) UIButton *installBtn;
@property (nonatomic, strong) UIButton *restoreBtn;
@property (nonatomic, strong) UIView *progressBox;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) UILabel *progressLabel;
@end
@implementation SimCardBox
@end

#pragma mark - 共用问题指南文案

static NSString *CBNGuideText(void) {
    return @"# 问题指南\n\n"
        "## 1. 点「开启 5G/5GA」后必做的一步\n"
        "写入完成后必须【手动关机再开机】：长按电源键+音量键，滑动关机；等屏幕完全变黑约 10 秒后，再按电源键开机。\n"
        "只开关飞行模式或重启 SIM 卡不会重读运营商 PRI，往往不生效或很快掉回 4G。\n\n"
        "## 2. 开机后信号栏怎么设置？\n"
        "打开「设置 → 蜂窝网络 → 点对应的那张卡 → 蜂窝数据选项（语音与数据）」，选择「启用 5G」或「自动 5G」。\n"
        "开机后请给手机 1～2 分钟完成网络注册，再看右上角图标。\n\n"
        "## 3. 有 5G 但没有 5GA，或者显示 5G 后掉回 4G？\n"
        "• 5GA（5G-Advanced）需要当地基站开通对应运营商的 5GA 频段（例如移动 n41 / n79 多载波聚合）且信号条件良好。如果所在地只有普通 5G 覆盖，显示 5G 属于正常现象。\n"
        "• 如果开启了却持续掉回 4G：先确认做过完整关机重启；然后在「语音与数据」里切换一次「启用 5G」。\n\n"
        "## 4. 某张卡突然「无服务」怎么办？\n"
        "• 第一步：设置 → 蜂窝网络 → 点那张卡 → 关闭再打开「启用此号码」。\n"
        "• 第二步：设置 → 蜂窝网络 → SIM 卡应用程序（卡贴菜单）→ 点一次「重启 SIM 卡」，等待 10～20 秒。\n"
        "• 仍不行：回来点对应卡片的「恢复配置」，关机重启还原官方配置。\n\n"
        "## 5. 能上网但打不了电话（VoLTE / VoNR）怎么办？\n"
        "• 原理：上网和打电话是两套通道。打电话需要先注册到运营商的 IMS 语音核心网，IMS 归属域与 PLMN（如联通 46001/46009、移动 46000/46002/46008）绑定。若写入的 IMS 归属域与你 SIM 卡真实归属不一致，就会出现能上网但打不了电话。\n"
        "• 解决办法：先点本卡右上角「更改」→「PLMN 归属域」。默认选「自动」（由系统按 SIM 卡真实 IMSI 匹配，多数卡适用）；若仍打不了，手动切换具体 PLMN（例如 46009 与 46001 互换测试，移动换 46002 / 46008 / 46000），选好后点「开启 5G/5GA」重新写入，再【关机重启】测试通话。\n"
        "• 也请确认：该号码本身已开通 VoLTE 高清通话业务，卡贴解锁处于正常状态。\n\n"
        "## 6. 四家运营商方案与安全说明\n"
        "• 广电：沿用已验证的官方 6.2.162 PRI + 广电官方配置流程。\n"
        "• 移动 / 联通 / 电信：统一使用各运营商官方 74.0.2 完整参数（保留官方 IMS 信令参数），写入官方配套 PRI，73.0 与 74.0.2 保持一致，且保持原生运营商包软链指向。\n"
        "• 所有写入前都会自动备份原文件；任何一步写入失败会自动回滚到写入前状态。\n"
        "• 「恢复配置」只还原当前这一张卡的软链与配置文件，不会把另一张卡的配置内容回滚掉（公共目录写入权限会恢复原生状态）。\n\n"
        "## 7. 卡贴菜单改不动配置？\n"
        "开启后会开启目录防回写锁（防止系统 OTA 把 5GA 刷掉）。如果要用卡贴菜单切运营商或重新解锁，先在本 App 对那张卡点「恢复配置」，再进卡贴菜单操作。\n\n"
        "## 8. 签名到期了，5GA 会失效吗？\n"
        "不会。配置已经写进手机系统运营商目录，App 过期打不开也不影响 5G/5GA。只有想重新写入或恢复时，才需要用新签名重新安装（同包名覆盖安装，原备份不丢）。\n\n"
        "## 9. 怎么用数据线连电脑把日志发给作者？\n"
        "1. 数据线连接手机与电脑，手机上点「信任此电脑」。\n"
        "2. 把本 App 打开放在前台（屏幕保持点亮，不要切后台）。App 会把每一步写入日志实时写入 engine_log.txt，并响应电脑发来的诊断指令。\n"
        "3. 告诉作者「已插上线」，作者可直接读取日志与快照文件。\n"
        "如果不方便插电脑，点右上角「日志 → 复制」，把日志复制发到微信也可以。";
}

#pragma mark - IPCC 目录查看（只读，核对写入结果）

@interface IPCCFileBrowserViewController ()
@property (nonatomic, strong) NSString *dirPath;
@property (nonatomic, strong) NSArray<NSDictionary *> *entries;
@property (nonatomic, strong) UIStackView *listStack;
@property (nonatomic, strong) UILabel *pathLabel;
@end

@implementation IPCCFileBrowserViewController

- (instancetype)initWithPath:(NSString *)path {
    self = [super init];
    if (self) {
        _dirPath = path.length ? path : @"/private/var/mobile/Library/Carrier Bundles/Overlay";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"IPCC 目录";
    self.view.backgroundColor = [UIColor clearColor]; // 透出 window 玻璃光晕背景
    self.view.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    self.navigationController.navigationBar.prefersLargeTitles = NO;
    self.navigationController.navigationBar.tintColor = CBNBlue();

    UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:@[@"Overlay", @"BundleLinks", @"Carrier Bundles"]];
    seg.selectedSegmentIndex = 0;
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

    [self reloadEntries];
}

- (void)onSegChanged:(UISegmentedControl *)seg {
    NSArray *paths = @[
        @"/private/var/mobile/Library/Carrier Bundles/Overlay",
        @"/private/var/mobile/Library/Carrier Bundles/BundleLinks",
        @"/private/var/mobile/Library/Carrier Bundles"
    ];
    if (seg.selectedSegmentIndex < 0 || seg.selectedSegmentIndex >= paths.count) return;
    self.dirPath = paths[seg.selectedSegmentIndex];
    [self reloadEntries];
}

- (void)reloadEntries {
    NSString *path = self.dirPath;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSArray *items = [[StandaloneEngine sharedEngine] ipccDirectoryEntriesAtPath:path];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (![self.dirPath isEqualToString:path]) return;
            [self renderEntries:items];
        });
    });
}

- (void)renderEntries:(NSArray<NSDictionary *> *)items {
    self.entries = items ?: @[];
    self.pathLabel.text = [NSString stringWithFormat:@"当前目录：%@\n共 %lu 项（点文件夹进入，点文件查看内容）", self.dirPath, (unsigned long)self.entries.count];
    for (UIView *v in self.listStack.arrangedSubviews) {
        [self.listStack removeArrangedSubview:v];
        [v removeFromSuperview];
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
            TextDetailViewController *detail = [[TextDetailViewController alloc] initWithTitle:e[@"name"] reportText:[prefix stringByAppendingString:content]];
            [self.navigationController pushViewController:detail animated:YES];
        });
    });
}

@end

#pragma mark - 18 Pro 锁定 IPCC 页面（全自动）

@interface LockedIPCCViewController ()
@property (nonatomic, strong) UIStackView *profileListStack;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIButton *lockButton;
@property (nonatomic, strong) UIButton *unlockButton;
@property (nonatomic, assign) BOOL busy;
@end

@implementation LockedIPCCViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"18 Pro 锁定 IPCC";
    self.view.backgroundColor = [UIColor clearColor]; // 透出 window 玻璃光晕背景
    self.view.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    self.navigationController.navigationBar.prefersLargeTitles = NO;
    self.navigationController.navigationBar.tintColor = CBNBlue();
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(onRefresh)];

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
    UILabel *title = MKLabel(@"全自动锁定 IPCC", 18, UIFontWeightBold, CBNInk());
    _statusLabel = MKLabel(@"正在扫描设备配置…", 13, UIFontWeightRegular, CBNSub());
    _profileListStack = [[UIStackView alloc] init];
    _profileListStack.axis = UILayoutConstraintAxisVertical;
    _profileListStack.spacing = 8;
    _profileListStack.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *note = MKLabel(@"前置条件：卡贴切模式后重启，屏幕显示英文运营商，两张卡均已在卡贴程序里加载 IPCC。\n\n本工具不破解运营商网络锁；执行前自动备份原配置，写入失败自动回滚。完成后需手动关机再开机生效。", 12, UIFontWeightRegular, CBNSub());
    [infoStack addArrangedSubview:title];
    [infoStack addArrangedSubview:_statusLabel];
    [infoStack addArrangedSubview:_profileListStack];
    [infoStack addArrangedSubview:note];
    [root addArrangedSubview:card];

    _lockButton = MKBtn(@"一键锁定 IPCC", CBNBlue(), [UIColor whiteColor], 14);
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

    UILabel *ver = MKLabel(@"v1.0.0 · iPhone 18 配置助手", 12, UIFontWeightRegular, [UIColor colorWithWhite:0.62 alpha:1]);
    ver.textAlignment = NSTextAlignmentCenter;
    [root addArrangedSubview:ver];

    [self refreshStatus];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshStatus];
}

- (void)onRefresh {
    [self refreshStatus];
}

- (void)refreshStatus {
    if (self.busy) return;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSDictionary *st = [[StandaloneEngine sharedEngine] ipccLockStatus];
        dispatch_async(dispatch_get_main_queue(), ^{
            [self applyStatus:st];
        });
    });
}

- (void)applyStatus:(NSDictionary *)st {
    NSArray *profiles = st[@"profiles"] ?: @[];
    BOOL locked = [st[@"overlayLocked"] boolValue];
    NSInteger matched = [st[@"matchedCount"] integerValue];
    self.statusLabel.text = [NSString stringWithFormat:@"扫描到 %lu 份 Overlay 配置 · IMS 归属域已匹配 %ld 份 · 目录%@",
                             (unsigned long)profiles.count, (long)matched, locked ? @"已锁定（0555 + uchg）" : @"未锁定"];
    self.statusLabel.textColor = locked ? CBNGreen() : CBNSub();

    for (UIView *v in self.profileListStack.arrangedSubviews) {
        [self.profileListStack removeArrangedSubview:v];
        [v removeFromSuperview];
    }
    for (NSDictionary *p in profiles) {
        BOOL ok = [p[@"matched"] boolValue];
        NSString *line = [NSString stringWithFormat:@"%@\nMNC %@ · 归属域 %@%@",
                          p[@"fileName"], p[@"mnc"], p[@"domain"], ok ? @"  ✓ 已写入" : @"  · 待写入"];
        UILabel *l = MKLabel(line, 12, UIFontWeightRegular, ok ? CBNGreen() : CBNInk());
        [self.profileListStack addArrangedSubview:l];
    }
    self.lockButton.enabled = !self.busy;
    self.unlockButton.enabled = !self.busy && locked;
}

- (void)setBusy:(BOOL)busy title:(NSString *)title {
    [self.lockButton setTitle:(busy ? @"正在执行全自动锁定…" : title) forState:UIControlStateNormal];
    self.lockButton.enabled = !busy;
    self.unlockButton.enabled = !busy;
}

- (void)onLockTapped {
    if (self.busy) return;
    self.busy = YES;
    [self setBusy:YES title:@"一键锁定 IPCC"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *err = nil;
        BOOL ok = [[StandaloneEngine sharedEngine] lockIPCCWithError:&err];
        dispatch_async(dispatch_get_main_queue(), ^{
            self.busy = NO;
            [self setBusy:NO title:@"一键锁定 IPCC"];
            [self showAlert:(ok ? @"锁定完成" : @"锁定失败")
                        msg:(ok ? @"IMS 注册代码已写入全部 Overlay 配置并锁定目录。\n请手动关机再开机生效；如需操作卡贴菜单或恢复配置，请先点「解锁目录」。"
                             : (err.localizedDescription ?: @"未知错误"))];
            [self refreshStatus];
        });
    });
}

- (void)onUnlockTapped {
    if (self.busy) return;
    self.busy = YES;
    [self setBusy:YES title:@"一键锁定 IPCC"];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *err = nil;
        BOOL ok = [[StandaloneEngine sharedEngine] unlockIPCCWithError:&err];
        dispatch_async(dispatch_get_main_queue(), ^{
            self.busy = NO;
            [self setBusy:NO title:@"一键锁定 IPCC"];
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
        [self setBusy:YES title:@"一键锁定 IPCC"];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSError *err = nil;
            BOOL ok = [[StandaloneEngine sharedEngine] restoreDefaultIPCCWithError:&err];
            dispatch_async(dispatch_get_main_queue(), ^{
                self.busy = NO;
                [self setBusy:NO title:@"一键锁定 IPCC"];
                [self showAlert:(ok ? @"已恢复默认" : @"恢复失败") msg:(ok ? @"自动写入的 IMS 注册代码已清除，Overlay 目录已解锁。如需生效请手动关机再开机。" : (err.localizedDescription ?: @"未知错误"))];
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

#pragma mark - 主界面

@interface ViewController ()
@end

@implementation ViewController {
    StandaloneEngine *eng;
    dispatch_queue_t workQueue;
    UIScrollView *_scrollView;
    UIStackView *_rootStack;
    SimCardBox *_box1;
    SimCardBox *_box2;
    NSString *_manualType1;   // nil = 自动识别
    NSString *_manualType2;
    BOOL _isBusy;
    NSString *_activeSlot;
    BOOL _refreshInFlight;
    BOOL _autoWarmTried;
    NSTimer *_statusTimer;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    CBNTraceLog(@"ViewController v1.0.0 clean UI viewDidLoad enter");
    self.title = @"18PM 5GA";
    self.view.backgroundColor = [UIColor clearColor]; // 透出 window 玻璃光晕背景
    self.view.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    self.navigationController.navigationBar.prefersLargeTitles = NO;
    self.navigationController.navigationBar.tintColor = CBNBlue();

    eng = [StandaloneEngine sharedEngine];
    [eng startUsbPolling];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onUsbTaskDone) name:@"CBN5GSAUsbTaskDone" object:nil];

    workQueue = dispatch_queue_create("com.xiaowang.18ipcc.work.v100", DISPATCH_QUEUE_SERIAL);

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"日志" style:UIBarButtonItemStylePlain target:self action:@selector(onOpenLogs)];

    [self buildSimpleUI];

    __weak typeof(self) ws = self;
    [eng setLogHandler:^(NSString *msg) {
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (!s || !s->_isBusy) return;
            SimCardBox *b = [s boxForSlot:s->_activeSlot];
            if (b) b.progressLabel.text = msg.length > 46 ? [[msg substringToIndex:46] stringByAppendingString:@"…"] : msg;
        });
    }];

    // 启动后台自动做一次轻量授权读取真实状态（不弹窗、不走 DocumentPicker）
    dispatch_async(workQueue, ^{
        [self refreshBothSlotsReadOnly];
    });
    [self startStatusTimer];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self startStatusTimer];
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{ [ws refreshBothSlotsReadOnly]; });
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_statusTimer invalidate];
    _statusTimer = nil;
}

- (void)startStatusTimer {
    if (_statusTimer) { [_statusTimer invalidate]; _statusTimer = nil; }
    __weak typeof(self) ws = self;
    _statusTimer = [NSTimer scheduledTimerWithTimeInterval:3.0 repeats:YES block:^(NSTimer *t) {
        ViewController *s = ws;
        if (!s || s->_isBusy || s->_refreshInFlight) return;
        if (s.view.window == nil) return;
        dispatch_async(s->workQueue, ^{ [s refreshBothSlotsReadOnly]; });
    }];
}

- (void)onTapStatusLabel:(UITapGestureRecognizer *)gr {
    if (_isBusy || _refreshInFlight) return;
    NSString *tapSlot = (gr.view.tag == 11) ? @"2" : @"1";
    SimCardBox *b = (gr.view.tag == 11) ? _box2 : _box1;
    b.statusLabel.text = @"… 正在获取权限并读取真实状态…";
    b.statusLabel.textColor = CBNBlue();
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        ViewController *s = ws;
        if (!s) return;
        BOOL okA = NO;
        @try { okA = [s ensureAccessAutoForSlot:tapSlot]; } @catch (__unused NSException *e) {}
        (void)okA;
        [s refreshBothSlotsReadOnly];
    });
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)onUsbTaskDone {
    if (_isBusy) return;
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{ [ws refreshBothSlotsReadOnly]; });
}

- (void)buildSimpleUI {
    _scrollView = [[UIScrollView alloc] init];
    _scrollView.alwaysBounceVertical = YES;
    _scrollView.showsVerticalScrollIndicator = NO;
    _scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_scrollView];
    [NSLayoutConstraint activateConstraints:@[
        [_scrollView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [_scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];

    _rootStack = [[UIStackView alloc] init];
    _rootStack.axis = UILayoutConstraintAxisVertical;
    _rootStack.spacing = 14;
    _rootStack.translatesAutoresizingMaskIntoConstraints = NO;
    [_scrollView addSubview:_rootStack];
    [NSLayoutConstraint activateConstraints:@[
        [_rootStack.topAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.topAnchor constant:14],
        [_rootStack.bottomAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.bottomAnchor constant:-24],
        [_rootStack.leadingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.leadingAnchor constant:16],
        [_rootStack.trailingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.trailingAnchor constant:-16]
    ]];

    _box1 = [self buildOneCardView:@"1"];
    _box2 = [self buildOneCardView:@"2"];
    [_rootStack addArrangedSubview:_box1.cardView];
    [_rootStack addArrangedSubview:_box2.cardView];

    // 问题指南（独立玻璃入口卡）
    UIStackView *guideStack = nil;
    UIView *guideCard = MKCard(&guideStack, 2, UIEdgeInsetsMake(12, 18, 12, 18));

    UIButton *guideBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    guideBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [guideBtn setTitle:@"问题指南" forState:UIControlStateNormal];
    [guideBtn setTitleColor:CBNInk() forState:UIControlStateNormal];
    guideBtn.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    guideBtn.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    guideBtn.userInteractionEnabled = NO; // 仅作外观显示，点击事件交给整张 guideCard 处理（整卡任意位置可点）

    UILabel *gArrow = MKLabel(@"›", 26, UIFontWeightRegular, CBNSub());
    gArrow.userInteractionEnabled = NO;
    UILabel *gSub = MKLabel(@"掉回 4G / 没有 5GA / 无服务 / 数据线拉日志说明", 12, UIFontWeightRegular, CBNSub());
    gSub.userInteractionEnabled = NO;

    [guideCard addSubview:guideBtn];
    [guideCard addSubview:gArrow];
    [guideCard addSubview:gSub];
    [NSLayoutConstraint activateConstraints:@[
        [guideBtn.topAnchor constraintEqualToAnchor:guideCard.topAnchor constant:12],
        [guideBtn.leadingAnchor constraintEqualToAnchor:guideCard.leadingAnchor constant:18],
        [guideBtn.trailingAnchor constraintLessThanOrEqualToAnchor:gArrow.leadingAnchor constant:-8],
        [gArrow.centerYAnchor constraintEqualToAnchor:guideCard.centerYAnchor],
        [gArrow.trailingAnchor constraintEqualToAnchor:guideCard.trailingAnchor constant:-18],
        [gSub.topAnchor constraintEqualToAnchor:guideBtn.bottomAnchor constant:2],
        [gSub.leadingAnchor constraintEqualToAnchor:guideBtn.leadingAnchor],
        [gSub.trailingAnchor constraintLessThanOrEqualToAnchor:gArrow.leadingAnchor],
        [gSub.bottomAnchor constraintEqualToAnchor:guideCard.bottomAnchor constant:-12],
        [guideCard.heightAnchor constraintGreaterThanOrEqualToConstant:72]
    ]];
    guideCard.userInteractionEnabled = YES;
    [guideCard addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onOpenGuide)]];
    guideCard.accessibilityTraits = UIAccessibilityTraitButton;
    guideCard.accessibilityHint = @"点击查看常见问题与电话排查方法";
    [_rootStack addArrangedSubview:guideCard];

    UIButton *bLogs = MKBtn(@"运行日志 / 调试", [UIColor whiteColor], CBNInk(), 14);
    bLogs.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    [bLogs.heightAnchor constraintEqualToConstant:44].active = YES;
    [bLogs addTarget:self action:@selector(onOpenLogs) forControlEvents:UIControlEventTouchUpInside];
    [_rootStack addArrangedSubview:bLogs];

    UILabel *ver = MKLabel(@"v1.0.0 · 支持移动 / 广电 / 联通 / 电信", 12, UIFontWeightRegular, [UIColor colorWithWhite:0.62 alpha:1]);
    ver.textAlignment = NSTextAlignmentCenter;
    [_rootStack addArrangedSubview:ver];
}

- (SimCardBox *)buildOneCardView:(NSString *)slot {
    SimCardBox *box = [SimCardBox new];
    UIStackView *st = nil;
    UIView *card = MKCard(&st, 10, UIEdgeInsetsMake(18, 18, 18, 18));
    box.cardView = card;

    // 顶行：卡 X 标签 + 运营商名 + 更改
    UIView *headRow = [[UIView alloc] init];
    headRow.translatesAutoresizingMaskIntoConstraints = NO;
    [headRow.heightAnchor constraintEqualToConstant:32].active = YES;

    UILabel *slotBadge = MKLabel([NSString stringWithFormat:@"卡 %@", slot], 14, UIFontWeightSemibold, CBNBlue());
    slotBadge.backgroundColor = [UIColor colorWithRed:0.30 green:0.58 blue:0.98 alpha:0.14];
    slotBadge.textAlignment = NSTextAlignmentCenter;
    slotBadge.layer.cornerRadius = 9;
    slotBadge.layer.borderWidth = 0.8;
    slotBadge.layer.borderColor = [UIColor colorWithRed:0.30 green:0.58 blue:0.98 alpha:0.30].CGColor;
    slotBadge.clipsToBounds = YES;
    slotBadge.translatesAutoresizingMaskIntoConstraints = NO;
    [slotBadge.widthAnchor constraintEqualToConstant:46].active = YES;
    [slotBadge.heightAnchor constraintEqualToConstant:26].active = YES;

    UILabel *titleL = MKLabel(@"识别中…", 20, UIFontWeightBold, CBNInk());
    box.titleLabel = titleL;

    UIButton *chg = [UIButton buttonWithType:UIButtonTypeSystem];
    [chg setTitle:@"更改" forState:UIControlStateNormal];
    chg.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    [chg setTitleColor:CBNSub() forState:UIControlStateNormal];
    chg.tag = [slot isEqualToString:@"1"] ? 101 : 102;
    [chg addTarget:self action:@selector(onChangeCarrier:) forControlEvents:UIControlEventTouchUpInside];
    chg.translatesAutoresizingMaskIntoConstraints = NO;
    box.changeBtn = chg;

    for (UIView *v in @[slotBadge, titleL, chg]) [headRow addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
        [slotBadge.leadingAnchor constraintEqualToAnchor:headRow.leadingAnchor],
        [slotBadge.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [titleL.leadingAnchor constraintEqualToAnchor:slotBadge.trailingAnchor constant:10],
        [titleL.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [chg.trailingAnchor constraintEqualToAnchor:headRow.trailingAnchor],
        [chg.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [titleL.trailingAnchor constraintLessThanOrEqualToAnchor:chg.leadingAnchor constant:-8]
    ]];
    [st addArrangedSubview:headRow];

    UILabel *stL = MKLabel(@"配置状态：查询中…", 15, UIFontWeightSemibold, CBNSub());
    stL.tag = [slot isEqualToString:@"2"] ? 11 : 12;
    stL.userInteractionEnabled = YES;
    [stL addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTapStatusLabel:)]];
    box.statusLabel = stL;
    [st addArrangedSubview:stL];

    UILabel *subL = MKLabel(@"", 12, UIFontWeightRegular, CBNSub());
    box.subStatusLabel = subL;
    [st addArrangedSubview:subL];

    // 按钮行：开启 5G/5GA + 恢复配置
    UIStackView *btnRow = [[UIStackView alloc] init];
    btnRow.axis = UILayoutConstraintAxisHorizontal;
    btnRow.spacing = 10;
    btnRow.distribution = UIStackViewDistributionFillEqually;
    btnRow.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *bInst = MKBtn(@"开启 5G/5GA", CBNBlue(), [UIColor whiteColor], 12);
    [bInst.heightAnchor constraintEqualToConstant:48].active = YES;
    bInst.tag = [slot isEqualToString:@"1"] ? 201 : 202;
    [bInst addTarget:self action:@selector(onInstallTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.installBtn = bInst;

    UIButton *bRest = MKBtn(@"恢复配置", [UIColor colorWithRed:0.94 green:0.95 blue:0.97 alpha:1], CBNInk(), 12);
    [bRest.heightAnchor constraintEqualToConstant:48].active = YES;
    bRest.tag = [slot isEqualToString:@"1"] ? 301 : 302;
    [bRest addTarget:self action:@selector(onRestoreTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.restoreBtn = bRest;

    [btnRow addArrangedSubview:bInst];
    [btnRow addArrangedSubview:bRest];
    [st addArrangedSubview:btnRow];

    // 进度区域（默认隐藏，操作时显示）
    UIView *pBox = [[UIView alloc] init];
    pBox.hidden = YES;
    pBox.translatesAutoresizingMaskIntoConstraints = NO;
    UIProgressView *pv = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    pv.progressTintColor = CBNBlue();
    pv.trackTintColor = [UIColor colorWithRed:0.90 green:0.92 blue:0.95 alpha:1];
    pv.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *pL = MKLabel(@"", 12, UIFontWeightRegular, CBNSub());
    [pBox addSubview:pv];
    [pBox addSubview:pL];
    [NSLayoutConstraint activateConstraints:@[
        [pv.topAnchor constraintEqualToAnchor:pBox.topAnchor],
        [pv.leadingAnchor constraintEqualToAnchor:pBox.leadingAnchor],
        [pv.trailingAnchor constraintEqualToAnchor:pBox.trailingAnchor],
        [pL.topAnchor constraintEqualToAnchor:pv.bottomAnchor constant:6],
        [pL.leadingAnchor constraintEqualToAnchor:pBox.leadingAnchor],
        [pL.trailingAnchor constraintEqualToAnchor:pBox.trailingAnchor],
        [pL.bottomAnchor constraintEqualToAnchor:pBox.bottomAnchor]
    ]];
    box.progressBox = pBox;
    box.progressView = pv;
    box.progressLabel = pL;
    [st addArrangedSubview:pBox];

    return box;
}

#pragma mark - 状态刷新与运营商选择

- (SimCardBox *)boxForSlot:(NSString *)s { return [s isEqualToString:@"1"] ? _box1 : _box2; }
- (NSString *)manualTypeForSlot:(NSString *)s { return [s isEqualToString:@"1"] ? _manualType1 : _manualType2; }
- (void)setManualType:(NSString *)t forSlot:(NSString *)s {
    if ([s isEqualToString:@"1"]) _manualType1 = t; else _manualType2 = t;
}

- (void)refreshBothSlotsReadOnly {
    if (_refreshInFlight) return;
    _refreshInFlight = YES;
    @try {
        // 后台先做幂等轻量系统读取权限（不弹窗、不走选文件夹），授权后读真实 Overlay 文件
        BOOL accessOK = NO;
        @try { accessOK = [eng ensureSystemAccess]; } @catch (__unused NSException *e) { accessOK = NO; }
        if (!accessOK && !_autoWarmTried) {
            _autoWarmTried = YES;
            @try {
                [eng warmHotdogServices];
                usleep(1000000);
                accessOK = [eng ensureSystemAccess];
            } @catch (__unused NSException *e) {}
        }

        NSDictionary *st1 = nil, *st2 = nil;
        @try {
            if (accessOK) {
                st1 = [eng statusWithSystemGrantForSlot:@"1" carrierType:_manualType1];
                st2 = [eng statusWithSystemGrantForSlot:@"2" carrierType:_manualType2];
            } else {
                st1 = [eng statusWithSlot:@"1" carrierType:_manualType1];
                st2 = [eng statusWithSlot:@"2" carrierType:_manualType2];
            }
        } @catch (__unused NSException *e) {}

        dispatch_async(dispatch_get_main_queue(), ^{
            self->_refreshInFlight = NO;
            if (self->_isBusy) return;
            if (st1) [self applyStatus:st1 toSlot:@"1"];
            if (st2) [self applyStatus:st2 toSlot:@"2"];
        });
    } @catch (__unused NSException *ex) {
        _refreshInFlight = NO;
    }
}

- (void)applyStatus:(NSDictionary *)st toSlot:(NSString *)slot {
    SimCardBox *b = [self boxForSlot:slot];
    if (!b || ![st isKindOfClass:[NSDictionary class]]) return;
    NSString *cType = st[@"carrier_type"] ?: @"unknown";
    NSString *title = [eng carrierTitleForType:cType];
    if ([cType isEqualToString:@"unknown"]) title = @"未识别";
    b.titleLabel.text = title;

    BOOL ready = [st[@"ok"] boolValue];
    BOOL ovRead = [st[@"ov_readable"] boolValue];
    if (ready) {
        b.statusLabel.text = @"● 已开启 5G/5GA";
        b.statusLabel.textColor = CBNGreen();
    } else if (!ovRead) {
        b.statusLabel.text = @"… 状态读取中（点此处立即刷新）";
        b.statusLabel.textColor = [UIColor colorWithRed:0.85 green:0.50 blue:0.06 alpha:1.0];
    } else {
        b.statusLabel.text = @"○ 未开启";
        b.statusLabel.textColor = CBNSub();
    }

    NSString *priVer = st[@"pri_version"] ?: @"";
    NSString *simMc = st[@"sim_mccmnc"] ?: @"";
    NSMutableString *sub = [NSMutableString string];
    if (simMc.length) [sub appendFormat:@"识别码 %@", simMc];
    if (ready && priVer.length && ![priVer hasPrefix:@"未读取"] && ![priVer hasPrefix:@"系统默认"]) {
        if (sub.length) [sub appendString:@" · "];
        [sub appendFormat:@"PRI %@", priVer];
    }
    if (!simMc.length && !ready) {
        if (sub.length) [sub appendString:@" · "];
        [sub appendString:@"未读到 SIM 码可点「更改」"];
    }
    NSString *plmnPref = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]] ?: @"auto";
    if (plmnPref.length == 5) {
        NSInteger v = plmnPref.integerValue;
        if (v >= 46000 && v <= 46020 && [plmnPref hasPrefix:@"46"]) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendFormat:@"PLMN %@", plmnPref];
        }
    }
    b.subStatusLabel.text = sub;
    b.subStatusLabel.hidden = (sub.length == 0);
}

- (void)onChangeCarrier:(UIButton *)sender {
    if (_isBusy) return;
    NSString *slot = (sender.tag == 101) ? @"1" : @"2";
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"卡 %@ 运营商选择", slot] message:@"默认自动识别 SIM 卡，仅在识别不准时手动指定" preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;
    NSArray *pairs = @[
        @[@"自动识别", @""],
        @[@"中国移动", @"cmcc"],
        @[@"中国联通", @"unicom"],
        @[@"中国电信", @"telecom"],
        @[@"中国广电", @"cbn"]
    ];
    for (NSArray *p in pairs) {
        NSString *title = p[0], *val = p[1];
        [a addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            ViewController *strong = ws;
            if (!strong) return;
            [strong setManualType:(val.length ? val : nil) forSlot:slot];
            dispatch_async(strong->workQueue, ^{
                ViewController *s2 = ws;
                if (!s2) return;
                @try { [s2->eng ensureSystemAccess]; } @catch (__unused NSException *e) {}
                NSDictionary *st = [s2->eng statusWithSystemGrantForSlot:slot carrierType:[s2 manualTypeForSlot:slot]];
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (ws) [ws applyStatus:st toSlot:slot];
                });
            });
        }]];
    }
    NSString *curPlmn = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]] ?: @"auto";
    NSString *plmnBtnTitle = [NSString stringWithFormat:@"PLMN 归属域：%@（电话打不通时切换）", [curPlmn isEqualToString:@"auto"] ? @"自动" : curPlmn];
    [a addAction:[UIAlertAction actionWithTitle:plmnBtnTitle style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        ViewController *s = ws;
        if (!s) return;
        [s onChoosePLMNForSlot:slot anchorView:sender];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView = sender;
    a.popoverPresentationController.sourceRect = sender.bounds;
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onChoosePLMNForSlot:(NSString *)slot anchorView:(UIView *)anchor {
    NSString *curPlmn = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]] ?: @"auto";
    NSString *cType = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"选择 PLMN 归属域（影响打电话 IMS 注册）"
                                                              message:@"默认“自动”由系统按 SIM 卡真实 IMSI 匹配。若开启后能上网但打不了电话，可切换 PLMN 写入后重启测试。"
                                                       preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;

    // Build entries: @[title, plmnValue, carrierType]
    NSMutableArray *entries = [NSMutableArray array];
    if ([cType isEqualToString:@"unicom"]) {
        [entries addObject:@[@"自动（跟随 SIM 归属域）", @"auto", @"unicom"]];
        [entries addObject:@[@"46001（联通常用归属）", @"46001", @"unicom"]];
        [entries addObject:@[@"46009（09 号段/部分卡）", @"46009", @"unicom"]];
        [entries addObject:@[@"46006", @"46006", @"unicom"]];
        [entries addObject:@[@"46010", @"46010", @"unicom"]];
    } else if ([cType isEqualToString:@"cmcc"]) {
        [entries addObject:@[@"自动（官方默认 mnc000）", @"auto", @"cmcc"]];
        [entries addObject:@[@"46000", @"46000", @"cmcc"]];
        [entries addObject:@[@"46002", @"46002", @"cmcc"]];
        [entries addObject:@[@"46008", @"46008", @"cmcc"]];
        [entries addObject:@[@"46007", @"46007", @"cmcc"]];
    } else if ([cType isEqualToString:@"telecom"]) {
        [entries addObject:@[@"自动（官方默认 mnc011）", @"auto", @"telecom"]];
        [entries addObject:@[@"46011", @"46011", @"telecom"]];
        [entries addObject:@[@"46003", @"46003", @"telecom"]];
        [entries addObject:@[@"46005", @"46005", @"telecom"]];
    } else if ([cType isEqualToString:@"cbn"]) {
        [entries addObject:@[@"46015（广电固定 PLMN，无需切换）", @"auto", @"cbn"]];
    } else {
        [entries addObject:@[@"自动（跟随 SIM 默认）", @"auto", @""]];
        [entries addObject:@[@"联通 46001", @"46001", @"unicom"]];
        [entries addObject:@[@"联通 46009", @"46009", @"unicom"]];
        [entries addObject:@[@"移动 46000", @"46000", @"cmcc"]];
        [entries addObject:@[@"移动 46002", @"46002", @"cmcc"]];
        [entries addObject:@[@"移动 46008", @"46008", @"cmcc"]];
        [entries addObject:@[@"电信 46011", @"46011", @"telecom"]];
    }

    for (NSArray *e in entries) {
        NSString *val = e[1];
        NSString *baseTitle = e[0];
        NSString *display = [val isEqualToString:curPlmn] ? [NSString stringWithFormat:@"%@  ✓", baseTitle] : baseTitle;
        [a addAction:[UIAlertAction actionWithTitle:display style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            ViewController *s = ws;
            if (!s) return;
            [[NSUserDefaults standardUserDefaults] setObject:val forKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]];
            // 若选了具体 PLMN 且当前手动指定了另一家运营商，联动把运营商改到对应家（自动识别时不动 manualType，因该码本身会被 auto 识别）
            NSString *mType = [s manualTypeForSlot:slot];
            NSString *curTypeNow = [s->eng normalizeCarrierType:mType forSlot:slot];
            if (![val isEqualToString:@"auto"] && [(NSString *)e[2] length] > 0 && [mType length] && ![curTypeNow isEqualToString:e[2]]) {
                [s setManualType:e[2] forSlot:slot];
            }
            [[NSUserDefaults standardUserDefaults] synchronize];
            dispatch_async(s->workQueue, ^{
                ViewController *s2 = ws;
                if (!s2) return;
                [s2 refreshBothSlotsReadOnly];
            });
            NSString *tipMsg = [val isEqualToString:@"auto"]
                ? @"已恢复为「自动」归属域。若需要生效，请点「开启 5G/5GA」写入并关机重启。"
                : [NSString stringWithFormat:@"已保存 PLMN %@ 并自动对齐 IMS 归属域。请点击「开启 5G/5GA」重新写入，写入完成后【手动关机再开机】测试打电话。", val];
            [s showAlert:@"PLMN 设置已保存" msg:tipMsg];
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView = anchor ?: self.view;
    a.popoverPresentationController.sourceRect = anchor ? anchor.bounds : self.view.bounds;
    [self presentViewController:a animated:YES completion:nil];
}

#pragma mark - 开启 / 恢复 操作流

- (void)setBusyUI:(BOOL)busy {
    _isBusy = busy;
    for (SimCardBox *b in @[_box1, _box2]) {
        b.installBtn.enabled = !busy;
        b.restoreBtn.enabled = !busy;
        b.changeBtn.enabled = !busy;
        b.installBtn.alpha = busy ? 0.5 : 1.0;
        b.restoreBtn.alpha = busy ? 0.5 : 1.0;
        if (!busy) b.progressBox.hidden = YES;
    }
}

- (void)updateProgressOnMainForSlot:(NSString *)slot step:(NSInteger)step total:(NSInteger)total text:(NSString *)text {
    SimCardBox *b = [self boxForSlot:slot];
    if (!b) return;
    b.progressBox.hidden = NO;
    if (total > 0) [b.progressView setProgress:((float)step / (float)total) animated:YES];
    if (text.length) b.progressLabel.text = text;
}

- (void)onInstallTapped:(UIButton *)sender {
    if (_isBusy) return;
    NSString *slot = (sender.tag == 201) ? @"1" : @"2";
    NSString *cType = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    if ([cType isEqualToString:@"unknown"]) {
        [self showAlert:@"未识别该卡运营商" msg:@"SIM 卡暂未上报运营商信息。请点卡片右上角的「更改」手动选择中国移动 / 联通 / 电信 / 广电后再开启。"];
        return;
    }
    NSString *title = [eng carrierTitleForType:cType];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"开启卡 %@（%@）5G/5GA？", slot, title]
        message:@"将写入该运营商官方 5G/5GA 参数并自动备份原配置（不改动另一张卡的配置）。\n\n完成后需要【手动关机再开机】生效。"
        preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"开始开启" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        if (ws) [ws runInstallSlot:slot type:cType];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onRestoreTapped:(UIButton *)sender {
    if (_isBusy) return;
    NSString *slot = (sender.tag == 301) ? @"1" : @"2";
    NSString *cType = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    NSString *title = [eng carrierTitleForType:cType];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"恢复卡 %@ 的原生配置？", slot]
        message:[NSString stringWithFormat:@"将把卡 %@（%@）的软链与运营商配置还原到本工具修改前的备份状态，不会回滚另一张卡的配置内容。\n\n恢复后需要【手动关机再开机】生效。", slot, title ?: @""]
        preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"恢复本卡" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        if (ws) [ws runRestoreSlot:slot type:cType];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

// 纯自动授权（温和串行重试，不使用 UIDocumentPicker 文件夹选择器，杜绝因文件选择器扩展导致的退桌面）
- (BOOL)ensureAccessAutoForSlot:(NSString *)slot {
    @try {
        if ([eng ensureSystemAccess]) {
            [[CBNLicense shared] reportDeviceInfoWithIMEI:nil]; // 提权后补报自动读取的 IMEI
            return YES;
        }
        [eng warmHotdogServices];
    } @catch (__unused NSException *ex) {}
    for (int i = 0; i < 6; i++) {
        usleep(1500000); // 1.5s
        __weak typeof(self) ws = self;
        NSString *txt = [NSString stringWithFormat:@"正在自动获取写入权限 (%d/6)…", i + 1];
        dispatch_async(dispatch_get_main_queue(), ^{ [ws updateProgressOnMainForSlot:slot step:i total:6 text:txt]; });
        @try {
            if ([eng ensureSystemAccess]) {
                [eng log:@"✅ 自动获取系统写入权限成功"];
                [[CBNLicense shared] reportDeviceInfoWithIMEI:nil]; // 提权后补报自动读取的 IMEI
                return YES;
            }
        } @catch (__unused NSException *ex) {}
    }
    return NO;
}

- (void)runInstallSlot:(NSString *)slot type:(NSString *)cType {
    [self setBusyUI:YES];
    _activeSlot = slot;
    [self updateProgressOnMainForSlot:slot step:0 total:5 text:@"正在准备系统权限…"];

    __weak typeof(self) ws = self;
    eng.progressHandler = ^(NSInteger step, NSInteger total, NSString *title) {
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (s && s->_isBusy) [s updateProgressOnMainForSlot:slot step:step total:total text:title];
        });
    };

    dispatch_async(workQueue, ^{
        @try {
            BOOL accessOK = [self ensureAccessAutoForSlot:slot];
            if (!accessOK) {
                [eng log:@"❌ 自动获取系统写入权限未通过，未改动任何文件"];
                dispatch_async(dispatch_get_main_queue(), ^{
                    [ws finishBusyAndRefresh];
                    [ws showAlert:@"暂时未获得写入权限" msg:@"系统写入授权暂未通过（未改动任何文件）。\n\n请保持屏幕常亮，退出后台其他占用卡贴通道的 App，稍等 10 秒后重新点「开启 5G/5GA」。若多次失败，可插数据线把日志发给作者排查。"];
                });
                return;
            }
            NSError *err = nil;
            BOOL ok = [eng installForSlot:slot carrierType:cType error:&err];
            NSString *reason = err.localizedDescription ?: @"";
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws finishBusyAndRefresh];
                if (ok) {
                    [ws showAlert:[NSString stringWithFormat:@"卡 %@ 写入成功 ✅", slot]
                              msg:@"5G/5GA 官方配置已写入并锁定。\n\n下一步：请【手动关机再开机】（长按电源键+音量键滑动关机，等屏幕全黑 10 秒后再按电源键开机）。开机后等待约 1 分钟看信号栏。\n\n若只有 5G 没出 5GA，可查看「问题指南」。"];
                } else {
                    [ws showAlert:@"写入未完成"
                              msg:[NSString stringWithFormat:@"具体原因：%@\n\n如显示已自动恢复原状，则手机配置未被改坏。请插数据线保持连接，把情况发给作者读取日志排查。", reason.length ? reason : @"未知原因"]];
                }
            });
        } @catch (NSException *ex) {
            CBNTraceLog(@"runInstallSlot exception: %@", ex.reason);
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws finishBusyAndRefresh];
                [ws showAlert:@"操作已安全中止" msg:[NSString stringWithFormat:@"捕获异常（未造成闪退）：%@", ex.reason ?: @"未知"]];
            });
        }
    });
}

- (void)runRestoreSlot:(NSString *)slot type:(NSString *)cType {
    [self setBusyUI:YES];
    _activeSlot = slot;
    [self updateProgressOnMainForSlot:slot step:0 total:3 text:@"正在准备恢复权限…"];

    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        @try {
            BOOL accessOK = [self ensureAccessAutoForSlot:slot];
            if (!accessOK) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    [ws finishBusyAndRefresh];
                    [ws showAlert:@"恢复未执行" msg:@"暂时未获得系统目录写入权限，未做任何改动。请稍等片刻再试。"];
                });
                return;
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws updateProgressOnMainForSlot:slot step:2 total:3 text:@"正在还原本卡配置…"];
            });
            NSError *err = nil;
            BOOL ok = [eng restoreForSlot:slot carrierType:cType error:&err];
            NSString *reason = err.localizedDescription ?: @"";
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws finishBusyAndRefresh];
                if (ok) {
                    [ws showAlert:@"本卡已恢复原生配置 ✅"
                              msg:[NSString stringWithFormat:@"卡 %@ 的软链与运营商配置已还原，另一张卡的配置内容未改动。\n\n请【手动关机再开机】使其生效。", slot]];
                } else {
                    [ws showAlert:@"恢复未完成" msg:(reason.length ? reason : @"未找到本卡对应的写入前备份，或权限未就绪。")];
                }
            });
        } @catch (NSException *ex) {
            CBNTraceLog(@"runRestoreSlot exception: %@", ex.reason);
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws finishBusyAndRefresh];
                [ws showAlert:@"恢复已安全中止" msg:(ex.reason ?: @"未知异常")];
            });
        }
    });
}

- (void)finishBusyAndRefresh {
    eng.progressHandler = nil;
    [self setBusyUI:NO];
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        if (ws) [ws refreshBothSlotsReadOnly];
    });
}

- (void)showAlert:(NSString *)title msg:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

#pragma mark - 问题指南 / 日志

- (void)onOpenLogs {
    [self.navigationController pushViewController:[[LogsViewController alloc] init] animated:YES];
}

- (void)onOpenGuide {
    [self.navigationController pushViewController:[[TextDetailViewController alloc] initWithTitle:@"问题指南" reportText:CBNGuideText()] animated:YES];
}

@end
