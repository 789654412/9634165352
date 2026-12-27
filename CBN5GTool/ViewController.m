#import "ViewController.h"
#import "StandaloneEngine.h"
#import "CBNTrace.h"
#import "CBNLicense.h"
#import <QuartzCore/QuartzCore.h>
#import <stdlib.h>

#pragma mark - 玻璃视觉基础

static UIColor *CBNBlue(void)      { return [UIColor colorWithRed:0.09 green:0.36 blue:0.88 alpha:1.0]; }
static UIColor *CBNIndigo(void)    { return [UIColor colorWithRed:0.30 green:0.24 blue:0.82 alpha:1.0]; }
static UIColor *CBNPurple(void)    { return [UIColor colorWithRed:0.52 green:0.28 blue:0.86 alpha:1.0]; }
static UIColor *CBNBg(void)        { return [UIColor colorWithRed:0.82 green:0.89 blue:0.99 alpha:1.0]; }
static UIColor *CBNInk(void)       { return [UIColor colorWithRed:0.11 green:0.14 blue:0.22 alpha:1.0]; }
static UIColor *CBNSub(void)       { return [UIColor colorWithRed:0.36 green:0.42 blue:0.54 alpha:1.0]; }
static UIColor *CBNGreen(void)     { return [UIColor colorWithRed:0.08 green:0.56 blue:0.32 alpha:1.0]; }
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

static UILabel *MKLabel(NSString *text, CGFloat size, UIFontWeight weight, UIColor *color) {
    UILabel *l = [[UILabel alloc] init];
    l.text = text;
    l.font = [UIFont systemFontOfSize:size weight:weight];
    l.textColor = color;
    l.numberOfLines = 0;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    return l;
}

// 实色卡片：近白底色 + 蓝色顶饰条 + 淡蓝描边与柔和投影，清晰不透明
static UIView *MKCard(UIStackView **outStack, CGFloat spacing, UIEdgeInsets insets) {
    UIView *card = [[UIView alloc] init];
    card.backgroundColor = CBNCardBg();
    card.layer.cornerRadius = 20.0;
    card.layer.borderWidth = 1.0;
    card.layer.borderColor = CBNCardBorder().CGColor;
    card.layer.shadowColor = [UIColor colorWithRed:0.16 green:0.28 blue:0.55 alpha:0.14].CGColor;
    card.layer.shadowOffset = CGSizeMake(0, 8);
    card.layer.shadowRadius = 18.0;
    card.layer.shadowOpacity = 1.0;
    card.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *accent = [[UIView alloc] init];
    accent.backgroundColor = CBNBlue();
    accent.layer.cornerRadius = 2.0;
    accent.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:accent];
    [NSLayoutConstraint activateConstraints:@[
        [accent.topAnchor constraintEqualToAnchor:card.topAnchor constant:0],
        [accent.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:18],
        [accent.widthAnchor constraintEqualToConstant:44],
        [accent.heightAnchor constraintEqualToConstant:4]
    ]];

    UIStackView *st = [[UIStackView alloc] init];
    st.axis = UILayoutConstraintAxisVertical;
    st.spacing = spacing;
    st.alignment = UIStackViewAlignmentFill;
    st.layoutMargins = insets;
    st.layoutMarginsRelativeArrangement = YES;
    st.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:st];
    CBNFill(st, card);
    if (outStack) *outStack = st;
    return card;
}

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

#pragma mark - 日志页（仅保留执行日志与异常记录）

@interface LogsViewController : UIViewController
@end
@implementation LogsViewController {
    UITextView *_tv;
    UISegmentedControl *_seg;
    UILabel *_metaLabel;
    NSTimer *_timer;
    NSArray<NSDictionary *> *_sources;
    NSString *_lastShownText;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"运行日志";
    self.view.backgroundColor = [UIColor clearColor]; // 透出 window 玻璃光晕背景
    _sources = @[
        @{@"title": @"执行日志（engine_log.txt，电脑拉取主文件）", @"file": @"engine_log.txt"},
        @{@"title": @"异常记录（exception_last.txt）", @"file": @"exception_last.txt"}
    ];

    UIView *topWrap = [[UIView alloc] init];
    topWrap.backgroundColor = [UIColor clearColor];
    topWrap.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:topWrap];

    _seg = [[UISegmentedControl alloc] initWithItems:@[@"执行", @"异常"]];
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

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[bRefresh, bCopy]];
    row.axis = UILayoutConstraintAxisVertical;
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
        if (!s) return;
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
    NSString *txt = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] ?: @"（暂无内容，执行一次操作后这里会有记录）";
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
@end

#pragma mark - 安全备份管理页

@interface BackupManagerViewController : UITableViewController <UIDocumentPickerDelegate>
@property (nonatomic, copy, nullable) void (^onBackupsChanged)(void);
@end

@implementation BackupManagerViewController {
    StandaloneEngine *_eng;
    NSArray<NSDictionary *> *_manualBackups;
    NSArray<NSDictionary *> *_autoBackups;
    BOOL _busy;
    UIActivityIndicatorView *_spinner;
}

- (instancetype)init {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        self.title = @"安全备份与恢复";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = CBNBg();
    self.view.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    _eng = [StandaloneEngine sharedEngine];
    _manualBackups = @[];
    _autoBackups = @[];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 68;

    UIBarButtonItem *addBtn = [[UIBarButtonItem alloc] initWithTitle:@"新建" style:UIBarButtonItemStyleDone target:self action:@selector(onCreateBackupTapped)];
    self.navigationItem.rightBarButtonItem = addBtn;

    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _spinner.hidesWhenStopped = YES;
    [self reloadBackups];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadBackups];
}

- (void)reloadBackups {
    NSArray<NSDictionary *> *all = [_eng listAllBackups] ?: @[];
    NSMutableArray *manual = [NSMutableArray array];
    NSMutableArray *autos = [NSMutableArray array];
    for (NSDictionary *bk in all) {
        if ([bk[@"kind"] isEqualToString:@"manual"]) [manual addObject:bk];
        else [autos addObject:bk];
    }
    _manualBackups = manual;
    _autoBackups = autos;
    [self.tableView reloadData];
    if (self.onBackupsChanged) self.onBackupsChanged();
}

- (void)setBusyState:(BOOL)busy title:(NSString *)title {
    _busy = busy;
    self.navigationItem.rightBarButtonItem.enabled = !busy;
    self.navigationItem.hidesBackButton = busy;
    self.navigationController.interactivePopGestureRecognizer.enabled = !busy;
    self.tableView.userInteractionEnabled = !busy;
    if (busy) {
        self.title = title ?: @"处理中…";
        [_spinner startAnimating];
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:_spinner];
    } else {
        self.title = @"安全备份与恢复";
        [_spinner stopAnimating];
        self.navigationItem.leftBarButtonItem = nil;
    }
}

- (void)showSimpleAlert:(NSString *)title msg:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (BOOL)ensureAccessForBackupOp {
    @try {
        if ([_eng ensureSystemAccess]) return YES;
        [_eng warmHotdogServices];
    } @catch (__unused NSException *ex) {}
    for (int i = 0; i < 6; i++) {
        usleep(1500000);
        @try {
            if ([_eng ensureSystemAccess]) return YES;
        } @catch (__unused NSException *ex) {}
    }
    return NO;
}

- (NSString *)formatBytes:(unsigned long long)bytes {
    if (bytes < 1024) return [NSString stringWithFormat:@"%llu B", bytes];
    if (bytes < 1024 * 1024) return [NSString stringWithFormat:@"%.1f KB", (double)bytes / 1024.0];
    return [NSString stringWithFormat:@"%.2f MB", (double)bytes / (1024.0 * 1024.0)];
}

- (void)onCreateBackupTapped {
    if (_busy) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"创建安全备份"
                                                              message:@"将完整保存双卡全部软链、Overlay 所有配置及四家 PRI/签名素材，并自动做 SHA-256 校验。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"备份备注（例如：重刷前正常5GA状态）";
        tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"立即备份" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        NSString *note = a.textFields.firstObject.text ?: @"";
        [ws runCreateBackupWithNote:note];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runCreateBackupWithNote:(NSString *)note {
    [self setBusyState:YES title:@"正在备份…"];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        BOOL okA = [sBg ensureAccessForBackupOp];
        NSDictionary *created = nil;
        NSError *err = nil;
        if (!okA) {
            err = [NSError errorWithDomain:@"SAGA" code:1001 userInfo:@{NSLocalizedDescriptionKey: @"暂时未获取系统目录读取权限，请保持屏幕常亮后重试。"}];
        } else {
            @try { created = [engRef createManualBackupWithNote:note error:&err]; }
            @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"备份异常"}]; }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil];
            [s reloadBackups];
            if (created) {
                [s showSimpleAlert:@"安全备份成功 ✅"
                               msg:[NSString stringWithFormat:@"备注：%@\n软链：%@ 条 · Overlay：%@ 个 · 素材：%@ 个\n已通过 SHA-256 完整性校验，保存在 Documents/SafeBackups。",
                                    created[@"title"] ?: @"手动备份", created[@"linkCount"] ?: @0, created[@"overlayCount"] ?: @0, created[@"extraFileCount"] ?: @0]];
            } else {
                [s showSimpleAlert:@"备份未完成" msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)onImportBackupTapped {
    if (_busy) return;
    @try {
        UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initWithDocumentTypes:@[@"public.json", @"public.data"] inMode:UIDocumentPickerModeImport];
        picker.delegate = self;
        picker.allowsMultipleSelection = NO;
        [self presentViewController:picker animated:YES completion:nil];
    } @catch (NSException *ex) {
        [self showSimpleAlert:@"无法打开文件选择器" msg:(ex.reason ?: @"请在「文件」App 或爱思/数据线中管理 .cbnbackup.json。")];
    }
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *url = urls.firstObject;
    if (!url) return;
    [self setBusyState:YES title:@"正在导入…"];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        NSError *err = nil;
        NSDictionary *imp = nil;
        @try { imp = [engRef importBackupFromURL:url error:&err]; }
        @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"导入异常"}]; }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil];
            [s reloadBackups];
            if (imp) {
                [s showSimpleAlert:@"导入成功 ✅"
                               msg:[NSString stringWithFormat:@"已校验并导入：%@\n软链：%@ 条 · Overlay：%@ 个 · 素材：%@ 个",
                                    imp[@"title"] ?: @"", imp[@"linkCount"] ?: @0, imp[@"overlayCount"] ?: @0, imp[@"extraFileCount"] ?: @0]];
            } else {
                [s showSimpleAlert:@"导入未完成" msg:(err.localizedDescription ?: @"文件格式或校验未通过。")];
            }
        });
    });
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return @"快捷操作";
    if (section == 1) return [NSString stringWithFormat:@"手动安全备份（%lu）", (unsigned long)_manualBackups.count];
    return [NSString stringWithFormat:@"自动快照与原始基线（%lu）", (unsigned long)_autoBackups.count];
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 2) return @"每次恢复前自动保存 pre_restore_* 安全点；original_baseline 受保护不可删除，兼容旧版手动备份。";
    return nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 2;
    if (section == 1) return MAX((NSInteger)1, (NSInteger)_manualBackups.count);
    return MAX((NSInteger)1, (NSInteger)_autoBackups.count);
}

- (NSDictionary *)backupForIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 1 && _manualBackups.count > 0) return _manualBackups[indexPath.row];
    if (indexPath.section == 2 && _autoBackups.count > 0) return _autoBackups[indexPath.row];
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"ActionCell"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ActionCell"];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        cell.textLabel.textColor = CBNBlue();
        cell.textLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
        cell.detailTextLabel.textColor = CBNSub();
        cell.detailTextLabel.numberOfLines = 0;
        if (indexPath.row == 0) {
            cell.textLabel.text = @"立即创建安全备份";
            cell.detailTextLabel.text = @"保存双卡软链、全部 Overlay 与四家 PRI（SHA-256 校验）";
        } else {
            cell.textLabel.text = @"导入外部备份";
            cell.detailTextLabel.text = @"导入 .cbnbackup.json 备份包";
        }
        return cell;
    }

    NSDictionary *bk = [self backupForIndexPath:indexPath];
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"BackupCell"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"BackupCell"];
    if (!bk) {
        cell.textLabel.text = (indexPath.section == 1) ? @"暂无手动安全备份" : @"暂无自动快照或原始基线";
        cell.textLabel.textColor = CBNSub();
        cell.textLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightRegular];
        cell.detailTextLabel.text = @"";
        cell.accessoryType = UITableViewCellAccessoryNone;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }

    NSString *kind = bk[@"kind"] ?: @"auto";
    NSString *badge = @"";
    if ([kind isEqualToString:@"baseline"]) badge = @"[基线] ";
    else if ([kind isEqualToString:@"pre_restore"]) badge = @"[恢复前] ";
    else if ([kind isEqualToString:@"auto"]) badge = @"[自动] ";
    cell.textLabel.text = [badge stringByAppendingString:(bk[@"title"] ?: bk[@"id"] ?: @"备份")];
    cell.textLabel.textColor = CBNInk();
    cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];

    NSString *szStr = [self formatBytes:[bk[@"totalBytes"] unsignedLongLongValue]];
    NSMutableString *detail = [NSMutableString stringWithFormat:@"%@ · %@\n软链 %@ · Overlay %@ · 素材 %@",
        bk[@"createdAt"] ?: @"", szStr, bk[@"linkCount"] ?: @0, bk[@"overlayCount"] ?: @0, bk[@"extraFileCount"] ?: @0];
    if (![bk[@"hasDirMeta"] boolValue]) [detail appendString:@" · 旧版兼容"];
    if (![bk[@"canDelete"] boolValue]) [detail appendString:@" · 受保护"];
    cell.detailTextLabel.text = detail;
    cell.detailTextLabel.textColor = CBNSub();
    cell.detailTextLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    cell.detailTextLabel.numberOfLines = 0;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (_busy) return;
    if (indexPath.section == 0) {
        if (indexPath.row == 0) [self onCreateBackupTapped];
        else [self onImportBackupTapped];
        return;
    }
    NSDictionary *bk = [self backupForIndexPath:indexPath];
    if (!bk) return;
    NSString *path = bk[@"path"];
    NSString *title = bk[@"title"] ?: bk[@"id"] ?: @"备份";
    UITableViewCell *cell = [tableView cellForRowAtIndexPath:indexPath];

    NSString *msg = [NSString stringWithFormat:@"目录：%@\n时间：%@\n大小：%@\n软链 %@ · Overlay %@ · 素材 %@",
        bk[@"id"] ?: @"", bk[@"createdAt"] ?: @"", [self formatBytes:[bk[@"totalBytes"] unsignedLongLongValue]],
        bk[@"linkCount"] ?: @0, bk[@"overlayCount"] ?: @0, bk[@"extraFileCount"] ?: @0];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;

    [sheet addAction:[UIAlertAction actionWithTitle:@"完整性校验" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws runVerifyBackupAtPath:path title:title];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"从该备份恢复" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws confirmRestoreBackupAtPath:path title:title];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"导出备份文件" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws runExportBackupAtPath:path anchorView:cell];
    }]];
    if ([bk[@"canDelete"] boolValue]) {
        [sheet addAction:[UIAlertAction actionWithTitle:@"删除此备份" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
            [ws confirmDeleteBackupAtPath:path title:title];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = cell ?: self.view;
    sheet.popoverPresentationController.sourceRect = cell ? cell.bounds : self.view.bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)runVerifyBackupAtPath:(NSString *)path title:(NSString *)title {
    [self setBusyState:YES title:@"校验中…"];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        NSDictionary *ver = [sBg->_eng verifyBackupAtPath:path];
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil];
            [s showSimpleAlert:title msg:(ver[@"summary"] ?: @"无校验结果")];
        });
    });
}

- (void)confirmRestoreBackupAtPath:(NSString *)path title:(NSString *)title {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"从「%@」完整恢复？", title]
                                                              message:@"恢复前会自动校验 SHA-256，并先保存当前状态为 pre_restore_* 安全点（选错也能随时还原）。\n\n恢复完成后需【手动关机再开机】生效。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"确认恢复" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        [ws runRestoreBackupAtPath:path title:title];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runRestoreBackupAtPath:(NSString *)path title:(NSString *)title {
    [self setBusyState:YES title:@"正在恢复…"];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        BOOL okA = [sBg ensureAccessForBackupOp];
        BOOL ok = NO;
        NSError *err = nil;
        if (!okA) {
            err = [NSError errorWithDomain:@"SAGA" code:1001 userInfo:@{NSLocalizedDescriptionKey: @"暂时未获取系统目录写入权限，未做任何改动。"}];
        } else {
            @try { ok = [engRef restoreFromBackupPath:path error:&err]; }
            @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"恢复异常"}]; }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil];
            [s reloadBackups];
            if (ok) {
                [s showSimpleAlert:@"恢复完成 ✅"
                               msg:[NSString stringWithFormat:@"已还原备份「%@」，恢复前状态已自动保存为 pre_restore_* 安全点。\n\n请【手动关机再开机】使配置生效。", title]];
            } else {
                [s showSimpleAlert:@"恢复未完成" msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)runExportBackupAtPath:(NSString *)path anchorView:(UIView *)anchor {
    [self setBusyState:YES title:@"打包导出…"];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        NSError *err = nil;
        NSURL *outURL = nil;
        @try { outURL = [sBg->_eng exportBackupAtPath:path error:&err]; }
        @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"导出异常"}]; }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil];
            if (outURL) {
                UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[outURL] applicationActivities:nil];
                av.popoverPresentationController.sourceView = anchor ?: s.view;
                av.popoverPresentationController.sourceRect = anchor ? anchor.bounds : s.view.bounds;
                [s presentViewController:av animated:YES completion:nil];
            } else {
                [s showSimpleAlert:@"导出未完成" msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)confirmDeleteBackupAtPath:(NSString *)path title:(NSString *)title {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"删除此备份？"
                                                              message:[NSString stringWithFormat:@"删除「%@」后不可撤销（不影响手机当前已生效的配置）。", title]
                                                       preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        BackupManagerViewController *s = ws;
        if (!s) return;
        NSError *err = nil;
        BOOL ok = [s->_eng deleteBackupAtPath:path error:&err];
        [s reloadBackups];
        if (!ok) [s showSimpleAlert:@"删除失败" msg:(err.localizedDescription ?: @"未知错误")];
    }]];
    [self presentViewController:a animated:YES completion:nil];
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
@property (nonatomic, assign) NSInteger mode; // 0=校验结果, 1=目录浏览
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

    UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:@[@"校验写入结果", @"Overlay", @"BundleLinks", @"Carrier Bundles"]];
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
        @"/private/var/mobile/Library/Carrier Bundles"
    ];
    if (seg.selectedSegmentIndex < 0 || seg.selectedSegmentIndex >= paths.count) return;
    self.mode = seg.selectedSegmentIndex;
    self.dirPath = paths[self.mode];
    [self reloadCurrent];
}

- (void)reloadCurrent {
    if (self.mode == 0) {
        [self renderVerification];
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
        NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
        NSDictionary *s1 = [eng ipccSlotStatusForSlot:@"1" carrierType:[ud stringForKey:@"ipcc_slot_carrier_1"]];
        NSDictionary *s2 = [eng ipccSlotStatusForSlot:@"2" carrierType:[ud stringForKey:@"ipcc_slot_carrier_2"]];
        dispatch_async(dispatch_get_main_queue(), ^{
            NSArray *all = overview[@"profiles"] ?: @[];
            NSInteger totalMatched = [overview[@"matchedCount"] integerValue];
            BOOL locked = [overview[@"overlayLocked"] boolValue];
            self.pathLabel.text = [NSString stringWithFormat:@"校验写入结果：共 %lu 份 Overlay · 归属域匹配 %ld 份 · 目录%@",
                                   (unsigned long)all.count, (long)totalMatched, locked ? @"已锁定（0555 + uchg）" : @"未锁定"];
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
                    NSString *line = [NSString stringWithFormat:@"%@\nMNC %@ · 实际 %@%@",
                                      p[@"fileName"], p[@"mnc"], cur, ok ? @"  ✓ 已写入" : [NSString stringWithFormat:@"\n应为 %@", p[@"domain"]]];
                    [cardStack addArrangedSubview:MKLabel(line, 12, UIFontWeightRegular, ok ? CBNGreen() : CBNInk())];
                }
                [self.listStack addArrangedSubview:card];
            }
        });
    });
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
            TextDetailViewController *detail = [[TextDetailViewController alloc] initWithTitle:e[@"name"] reportText:[prefix stringByAppendingString:content]];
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

@interface CBNSpeedTester : NSObject
+ (void)startWithProgress:(void (^)(NSString *stage))onStage
               completion:(void (^)(double downMbps, double upMbps, double latencyMs, NSString *error))completion;
@end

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
    UILabel *_speedResultLabel;
    UIButton *_speedButton;
    UILabel *_backupSubLabel;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    CBNTraceLog(@"ViewController v1.0.0 clean UI viewDidLoad enter");
    self.title = @"18PM 5GA";
    self.view.backgroundColor = [UIColor clearColor]; // 透出 window 玻璃光晕背景
    self.view.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    self.navigationController.navigationBar.prefersLargeTitles = NO;
    self.navigationController.navigationBar.tintColor = [UIColor whiteColor];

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
    [self refreshBackupCardSummary];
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

    // 安全备份与恢复（整卡可点击，上游 v1.4.0 模块）
    UIStackView *bkStack = nil;
    UIView *backupCard = MKCard(&bkStack, 2, UIEdgeInsetsMake(12, 18, 12, 18));

    UILabel *bkTitle = MKLabel(@"安全备份与恢复", 17, UIFontWeightSemibold, CBNInk());
    bkTitle.userInteractionEnabled = NO;
    UILabel *bkArrow = MKLabel(@"›", 26, UIFontWeightRegular, CBNSub());
    bkArrow.userInteractionEnabled = NO;
    _backupSubLabel = MKLabel(@"手动备份 / 校验 / 导入导出 / 整机恢复", 12, UIFontWeightRegular, CBNSub());
    _backupSubLabel.userInteractionEnabled = NO;

    [backupCard addSubview:bkTitle];
    [backupCard addSubview:bkArrow];
    [backupCard addSubview:_backupSubLabel];
    [NSLayoutConstraint activateConstraints:@[
        [bkTitle.topAnchor constraintEqualToAnchor:backupCard.topAnchor constant:12],
        [bkTitle.leadingAnchor constraintEqualToAnchor:backupCard.leadingAnchor constant:18],
        [bkTitle.trailingAnchor constraintLessThanOrEqualToAnchor:bkArrow.leadingAnchor constant:-8],
        [bkArrow.centerYAnchor constraintEqualToAnchor:backupCard.centerYAnchor],
        [bkArrow.trailingAnchor constraintEqualToAnchor:backupCard.trailingAnchor constant:-18],
        [_backupSubLabel.topAnchor constraintEqualToAnchor:bkTitle.bottomAnchor constant:2],
        [_backupSubLabel.leadingAnchor constraintEqualToAnchor:bkTitle.leadingAnchor],
        [_backupSubLabel.trailingAnchor constraintLessThanOrEqualToAnchor:bkArrow.leadingAnchor],
        [_backupSubLabel.bottomAnchor constraintEqualToAnchor:backupCard.bottomAnchor constant:-12],
        [backupCard.heightAnchor constraintGreaterThanOrEqualToConstant:72]
    ]];
    backupCard.userInteractionEnabled = YES;
    [backupCard addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onOpenBackups)]];
    backupCard.accessibilityTraits = UIAccessibilityTraitButton;
    [_rootStack addArrangedSubview:backupCard];
    [self refreshBackupCardSummary];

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

    // 一键测速卡（实色卡片，使用系统原生网络请求，无需第三方 SDK）
    UIStackView *speedStack = nil;
    UIView *speedCard = MKCard(&speedStack, 10, UIEdgeInsetsMake(16, 16, 16, 16));
    UILabel *speedTitle = MKLabel(@"⚡ 一键测速", 18, UIFontWeightBold, CBNInk());
    UILabel *speedTip = MKLabel(@"检测当前网络实际延迟、下载与上传速度（移动数据 / Wi-Fi 均可）", 12, UIFontWeightRegular, CBNSub());
    _speedResultLabel = MKLabel(@"点击下方按钮开始测速", 15, UIFontWeightSemibold, CBNBlue());
    [speedStack addArrangedSubview:speedTitle];
    [speedStack addArrangedSubview:speedTip];
    [speedStack addArrangedSubview:_speedResultLabel];

    _speedButton = MKBtn(@"⚡ 一键测速", CBNBlue(), [UIColor whiteColor], 12);
    _speedButton.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    [_speedButton.heightAnchor constraintEqualToConstant:46].active = YES;
    [_speedButton addTarget:self action:@selector(onSpeedTapped) forControlEvents:UIControlEventTouchUpInside];
    [speedStack addArrangedSubview:_speedButton];
    [_rootStack addArrangedSubview:speedCard];

    UIButton *bLogs = MKBtn(@"运行日志 / 调试", [UIColor whiteColor], CBNInk(), 14);
    bLogs.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    [bLogs.heightAnchor constraintEqualToConstant:44].active = YES;
    [bLogs addTarget:self action:@selector(onOpenLogs) forControlEvents:UIControlEventTouchUpInside];
    [_rootStack addArrangedSubview:bLogs];

    NSString *verStr = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"1.0.0";
    UILabel *ver = MKLabel([NSString stringWithFormat:@"v%@ · v1.4.0 内核 · 安全备份与恢复 / 独立5G开关", verStr], 12, UIFontWeightRegular, [UIColor colorWithWhite:0.62 alpha:1]);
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

    UIColor *slotTint = [slot isEqualToString:@"1"] ? CBNBlue() : CBNPurple();
    UILabel *slotBadge = MKLabel([NSString stringWithFormat:@"卡 %@", slot], 14, UIFontWeightSemibold, slotTint);
    slotBadge.backgroundColor = [slotTint colorWithAlphaComponent:0.12];
    slotBadge.textAlignment = NSTextAlignmentCenter;
    slotBadge.layer.cornerRadius = 9;
    slotBadge.layer.borderWidth = 0.8;
    slotBadge.layer.borderColor = [slotTint colorWithAlphaComponent:0.35].CGColor;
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

    // 按钮行：开启 5G/5GA + 恢复配置（竖向上下排列）
    UIStackView *btnRow = [[UIStackView alloc] init];
    btnRow.axis = UILayoutConstraintAxisVertical;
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
    if (ready && st[@"sa_switch_on"] != nil) {
        if (sub.length) [sub appendString:@" · "];
        [sub appendString:([st[@"sa_switch_on"] boolValue] ? @"独立5G已开" : @"⚠️ 独立5G隐藏，点开启")];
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

#pragma mark - 一键测速

- (void)onSpeedTapped {
    if (!_speedButton.enabled) return;
    _speedButton.enabled = NO;
    _speedResultLabel.textColor = CBNSub();
    _speedResultLabel.text = @"① 测试延迟…";
    __weak typeof(self) ws = self;
    [CBNSpeedTester startWithProgress:^(NSString *stage) {
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (s) s->_speedResultLabel.text = stage;
        });
    } completion:^(double downMbps, double upMbps, double latencyMs, NSString *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (!s) return;
            s->_speedButton.enabled = YES;
            if (error.length) {
                s->_speedResultLabel.textColor = [UIColor colorWithRed:0.78 green:0.22 blue:0.20 alpha:1.0];
                s->_speedResultLabel.text = error;
                return;
            }
            s->_speedResultLabel.textColor = CBNGreen();
            s->_speedResultLabel.text = [NSString stringWithFormat:@"下载 %.1f Mbps · 上传 %.1f Mbps\n延迟 %.0f ms",
                                         downMbps, upMbps, latencyMs];
        });
    }];
}

- (void)refreshBackupCardSummary {
    if (!_backupSubLabel) return;
    NSArray<NSDictionary *> *all = [eng listAllBackups] ?: @[];
    if (all.count == 0) {
        _backupSubLabel.text = @"暂无备份，点此创建手动安全备份或导入备份文件";
        return;
    }
    NSUInteger manualCnt = 0;
    for (NSDictionary *bk in all) {
        if ([bk[@"kind"] isEqualToString:@"manual"]) manualCnt++;
    }
    NSDictionary *latest = all.firstObject;
    _backupSubLabel.text = [NSString stringWithFormat:@"共 %lu 份备份（手动 %lu）· 最近 %@",
        (unsigned long)all.count, (unsigned long)manualCnt, latest[@"createdAt"] ?: @""];
}

- (void)onOpenBackups {
    if (_isBusy) return;
    BackupManagerViewController *vc = [[BackupManagerViewController alloc] init];
    __weak typeof(self) ws = self;
    vc.onBackupsChanged = ^{
        [ws refreshBackupCardSummary];
    };
    [self.navigationController pushViewController:vc animated:YES];
}

#pragma mark - 问题指南 / 日志

- (void)onOpenLogs {
    [self.navigationController pushViewController:[[LogsViewController alloc] init] animated:YES];
}

- (void)onOpenGuide {
    [self.navigationController pushViewController:[[TextDetailViewController alloc] initWithTitle:@"问题指南" reportText:CBNGuideText()] animated:YES];
}

@end
