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

#import "ViewController.h"
#import "UIHelpers.h"
#import "CBNCustomUI.h"
#import "SecondaryViewControllers.h"
#import "StandaloneEngine.h"
#import "CBNTrace.h"
#include <unistd.h>

#pragma mark - 单张 SIM 卡视图模型

@interface SimCardBox : NSObject
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *changeBtn;
@property (nonatomic, strong) UIImageView *statusIcon;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *subStatusLabel;
@property (nonatomic, strong) UIButton *installBtn;
@property (nonatomic, strong) UIButton *restoreBtn;
@property (nonatomic, strong) UIView *progressBox;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) UILabel *progressLabel;
@property (nonatomic, strong) UIButton *cancelBtn;
@end
@implementation SimCardBox
@end

#pragma mark - 主界面

@interface ViewController ()
@property (atomic, assign) BOOL cancelAccessRequested;
@property (atomic, assign) BOOL inWritePhase;
@end

@implementation ViewController {
    StandaloneEngine *eng;
    dispatch_queue_t workQueue;
    SA_AmbientBackdropView *_backdrop;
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
    BOOL _lastGrantOK;
    BOOL _assetCheckDone;
    NSTimer *_statusTimer;
    UILabel *_backupSubLabel;
    UILabel *_speedResultLabel;
    UIButton *_speedButton;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    CBNTraceLog(@"ViewController v%@ UI viewDidLoad enter", [StandaloneEngine appVersionDisplay]);
    self.title = @"18PM 5GA";
    self.view.backgroundColor = [UIColor clearColor];
    self.navigationController.navigationBar.prefersLargeTitles = YES;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;
    self.navigationController.navigationBar.tintColor = CBNBlue();
    if (!SA_IsLiquidGlassAvailable()) {
        UINavigationBarAppearance *stdNav = [[UINavigationBarAppearance alloc] init];
        [stdNav configureWithDefaultBackground];
        UINavigationBarAppearance *edgeNav = [[UINavigationBarAppearance alloc] init];
        [edgeNav configureWithTransparentBackground];
        self.navigationItem.standardAppearance = stdNav;
        self.navigationItem.compactAppearance = stdNav;
        self.navigationItem.scrollEdgeAppearance = edgeNav;
    }
    _backdrop = SA_InstallAmbientBackdrop(self.view);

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
            if (!s || !s->_isBusy || !s.inWritePhase) return;
            SimCardBox *b = [s boxForSlot:s->_activeSlot];
            if (b && [msg hasPrefix:@"══"]) return;
            if (b && msg.length > 0 && msg.length <= 42) b.progressLabel.text = msg;
        });
    }];

    // 启动后台自动做一次轻量授权读取真实状态 + 单次内置素材完整性自检
    dispatch_async(workQueue, ^{
        ViewController *s = ws;
        if (!s) return;
        [s refreshBothSlotsReadOnly];
        if (!s->_assetCheckDone) {
            s->_assetCheckDone = YES;
            NSDictionary *assetRes = [s->eng verifyBundledAssets];
            if (![assetRes[@"ok"] boolValue]) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    ViewController *sMain = ws;
                    if (!sMain) return;
                    [sMain showAlert:@"检测到安装包异常" msg:(assetRes[@"summary"] ?: @"内置配置素材异常，请重新安装本 App。")];
                });
            }
        }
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

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [_backdrop startAmbientMotion];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_statusTimer invalidate];
    _statusTimer = nil;
    [_backdrop stopAmbientMotion];
}

- (void)startStatusTimer {
    if (_statusTimer) { [_statusTimer invalidate]; _statusTimer = nil; }
    __weak typeof(self) ws = self;
    _statusTimer = [NSTimer scheduledTimerWithTimeInterval:3.0 repeats:YES block:^(NSTimer *t) {
        ViewController *s = ws;
        if (!s || s->_isBusy || s->_refreshInFlight) return;
        if (s.view.window == nil) return;
        dispatch_async(s->workQueue, ^{ [ws refreshBothSlotsReadOnly]; });
    }];
}

- (void)onTapStatusLabel:(UITapGestureRecognizer *)gr {
    if (_isBusy || _refreshInFlight) return;
    SimCardBox *b = (gr.view.tag == 11) ? _box2 : _box1;
    b.statusLabel.text = @"正在刷新状态…";
    b.statusLabel.textColor = CBNBlue();
    _lastGrantOK = NO;
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        ViewController *s = ws;
        if (!s) return;
        BOOL okA = NO;
        @try { okA = [s->eng ensureSystemAccessOnce]; } @catch (__unused NSException *e) {}
        s->_lastGrantOK = okA;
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
    _scrollView.backgroundColor = [UIColor clearColor];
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
    // 背景光晕视图占用了 subviews[0]，显式绑定滚动视图以便 iOS 15–27 正确联动大标题收起与导航栏材质
    [self setContentScrollView:_scrollView forEdge:NSDirectionalRectEdgeAll];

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

    UILabel *bkSub = nil;
    UIView *backupCard = MKRowCard(@"clock.arrow.circlepath", CBNBlue(),
                                   @"安全备份与恢复",
                                   @"手动备份 / 校验 / 兜底与强力重置",
                                   &bkSub, self, @selector(onOpenBackups));
    _backupSubLabel = bkSub;
    [_rootStack addArrangedSubview:backupCard];
    [self refreshBackupCardSummary];
    // 一键测速（内置，无第三方 SDK）
    UIStackView *speedStack = nil;
    UIView *speedCard = MKCard(&speedStack, 10, UIEdgeInsetsMake(16, 16, 16, 16));
    UILabel *speedTitle = MKLabel(@"一键测速", 17, UIFontWeightSemibold, CBNInk());
    UILabel *speedTip = MKLabel(@"检测当前网络延迟、下载与上传速度（移动数据 / Wi-Fi）", 12, UIFontWeightRegular, CBNSub());
    _speedResultLabel = MKLabel(@"点击下方按钮开始测速", 14, UIFontWeightSemibold, CBNBlue());
    UIButton *bSpeed = MKCfgBtn(@"开始测速", @"bolt.fill", YES, CBNBlue(), [UIColor whiteColor], 15);
    [bSpeed.heightAnchor constraintEqualToConstant:44].active = YES;
    [bSpeed addTarget:self action:@selector(onSpeedTapped) forControlEvents:UIControlEventTouchUpInside];
    _speedButton = bSpeed;
    [speedStack addArrangedSubview:speedTitle];
    [speedStack addArrangedSubview:speedTip];
    [speedStack addArrangedSubview:_speedResultLabel];
    [speedStack addArrangedSubview:bSpeed];
    [_rootStack addArrangedSubview:speedCard];

}

- (SimCardBox *)buildOneCardView:(NSString *)slot {
    SimCardBox *box = [SimCardBox new];
    UIStackView *st = nil;
    UIView *card = MKCard(&st, 12, UIEdgeInsetsMake(18, 18, 18, 18));
    box.cardView = card;

    // 顶行：SIM 徽标 + 运营商名 + 原生 UIMenu「更改」
    UIView *headRow = [[UIView alloc] init];
    headRow.translatesAutoresizingMaskIntoConstraints = NO;
    [headRow.heightAnchor constraintEqualToConstant:32].active = YES;

    UIView *slotPill = [[UIView alloc] init];
    slotPill.backgroundColor = [CBNBlue() colorWithAlphaComponent:0.14];
    SA_ApplySquircle(slotPill, 13.0);
    slotPill.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *simIc = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIFontWeightSemibold];
    UIImageView *simIV = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"simcard.fill" withConfiguration:simIc]];
    simIV.tintColor = CBNBlue();
    simIV.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *slotNum = MKLabel([NSString stringWithFormat:@"卡 %@", slot], 13, UIFontWeightSemibold, CBNBlue());
    [slotPill addSubview:simIV];
    [slotPill addSubview:slotNum];
    [NSLayoutConstraint activateConstraints:@[
        [simIV.leadingAnchor constraintEqualToAnchor:slotPill.leadingAnchor constant:8],
        [simIV.centerYAnchor constraintEqualToAnchor:slotPill.centerYAnchor],
        [slotNum.leadingAnchor constraintEqualToAnchor:simIV.trailingAnchor constant:4],
        [slotNum.trailingAnchor constraintEqualToAnchor:slotPill.trailingAnchor constant:-8],
        [slotNum.centerYAnchor constraintEqualToAnchor:slotPill.centerYAnchor],
        [slotPill.heightAnchor constraintEqualToConstant:26]
    ]];

    UILabel *titleL = MKLabel(@"识别中…", 20, UIFontWeightBold, CBNInk());
    box.titleLabel = titleL;

    UIButtonConfiguration *chgCfg = [UIButtonConfiguration plainButtonConfiguration];
    chgCfg.title = @"更改";
    chgCfg.baseForegroundColor = CBNBlue();
    chgCfg.image = [UIImage systemImageNamed:@"chevron.down" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:10 weight:UIFontWeightBold]];
    chgCfg.imagePlacement = NSDirectionalRectEdgeTrailing;
    chgCfg.imagePadding = 3.0;
    chgCfg.contentInsets = NSDirectionalEdgeInsetsMake(6, 10, 6, 4);
    chgCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        return out;
    };
    UIButton *chg = [UIButton buttonWithConfiguration:chgCfg primaryAction:nil];
    chg.tag = [slot isEqualToString:@"1"] ? 101 : 102;
    chg.showsMenuAsPrimaryAction = YES;
    chg.menu = [self carrierMenuForSlot:slot];
    chg.translatesAutoresizingMaskIntoConstraints = NO;
    box.changeBtn = chg;

    for (UIView *v in @[slotPill, titleL, chg]) [headRow addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
        [slotPill.leadingAnchor constraintEqualToAnchor:headRow.leadingAnchor],
        [slotPill.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [titleL.leadingAnchor constraintEqualToAnchor:slotPill.trailingAnchor constant:10],
        [titleL.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [chg.trailingAnchor constraintEqualToAnchor:headRow.trailingAnchor],
        [chg.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [titleL.trailingAnchor constraintLessThanOrEqualToAnchor:chg.leadingAnchor constant:-6]
    ]];
    [st addArrangedSubview:headRow];

    // 状态行：SF Symbol 图标 + 文字（整行点击强制刷新）
    UIStackView *stRow = [[UIStackView alloc] init];
    stRow.axis = UILayoutConstraintAxisHorizontal;
    stRow.alignment = UIStackViewAlignmentCenter;
    stRow.spacing = 6;
    stRow.tag = [slot isEqualToString:@"2"] ? 11 : 12;
    stRow.userInteractionEnabled = YES;
    [stRow addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTapStatusLabel:)]];
    stRow.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *stIc = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIFontWeightSemibold];
    UIImageView *stIV = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"circle" withConfiguration:stIc]];
    stIV.tintColor = CBNSub();
    stIV.contentMode = UIViewContentModeScaleAspectFit;
    stIV.translatesAutoresizingMaskIntoConstraints = NO;
    [stIV.widthAnchor constraintEqualToConstant:17].active = YES;
    [stIV.heightAnchor constraintEqualToConstant:17].active = YES;
    box.statusIcon = stIV;

    UILabel *stL = MKLabel(@"查询中…", 15, UIFontWeightSemibold, CBNSub());
    box.statusLabel = stL;
    [stRow addArrangedSubview:stIV];
    [stRow addArrangedSubview:stL];

    UIStackView *statusGroup = [[UIStackView alloc] initWithArrangedSubviews:@[stRow]];
    statusGroup.axis = UILayoutConstraintAxisVertical;
    statusGroup.spacing = 3;
    statusGroup.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *subL = MKLabel(@"", 12, UIFontWeightRegular, CBNSub());
    box.subStatusLabel = subL;
    [statusGroup addArrangedSubview:subL];
    [st addArrangedSubview:statusGroup];

    // 按钮行：iOS 26+ 原生 Liquid Glass 按钮，低版本回退 filled + tinted 胶囊
    UIStackView *btnRow = [[UIStackView alloc] init];
    btnRow.axis = UILayoutConstraintAxisHorizontal;
    btnRow.spacing = 10;
    btnRow.distribution = UIStackViewDistributionFillEqually;
    btnRow.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *bInst = MKCfgBtn(@"开启 5G/5GA", @"bolt.fill", YES, CBNBlue(), [UIColor whiteColor], 15);
    [bInst.heightAnchor constraintEqualToConstant:48].active = YES;
    bInst.tag = [slot isEqualToString:@"1"] ? 201 : 202;
    [bInst addTarget:self action:@selector(onInstallTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.installBtn = bInst;

    UIButton *bRest = MKCfgBtn(@"恢复配置", @"arrow.counterclockwise", NO, CBNBlue(), CBNBlue(), 15);
    [bRest.heightAnchor constraintEqualToConstant:48].active = YES;
    bRest.tag = [slot isEqualToString:@"1"] ? 301 : 302;
    [bRest addTarget:self action:@selector(onRestoreTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.restoreBtn = bRest;

    [btnRow addArrangedSubview:bInst];
    [btnRow addArrangedSubview:bRest];
    [st addArrangedSubview:btnRow];

    // 进度区域（默认隐藏；权限等待阶段显示「取消」，开始写入后自动隐藏）
    UIView *pBox = [[UIView alloc] init];
    pBox.hidden = YES;
    pBox.translatesAutoresizingMaskIntoConstraints = NO;
    UIProgressView *pv = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    pv.progressTintColor = CBNBlue();
    pv.trackTintColor = [UIColor tertiarySystemFillColor];
    SA_ApplySquircle(pv, 3.0);
    pv.clipsToBounds = YES;
    pv.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *pL = MKLabel(@"", 12, UIFontWeightMedium, CBNSub());
    pL.numberOfLines = 1;
    pL.lineBreakMode = NSLineBreakByTruncatingTail;

    UIButtonConfiguration *cCfg = [UIButtonConfiguration plainButtonConfiguration];
    cCfg.title = @"取消";
    cCfg.baseForegroundColor = CBNBlue();
    cCfg.contentInsets = NSDirectionalEdgeInsetsMake(0, 8, 0, 0);
    cCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
        return out;
    };
    UIButton *cBtn = [UIButton buttonWithConfiguration:cCfg primaryAction:nil];
    cBtn.hidden = YES;
    cBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [cBtn addTarget:self action:@selector(onCancelAccessTapped) forControlEvents:UIControlEventTouchUpInside];

    [pBox addSubview:pv];
    [pBox addSubview:pL];
    [pBox addSubview:cBtn];
    [NSLayoutConstraint activateConstraints:@[
        [pv.topAnchor constraintEqualToAnchor:pBox.topAnchor constant:2],
        [pv.leadingAnchor constraintEqualToAnchor:pBox.leadingAnchor],
        [pv.trailingAnchor constraintEqualToAnchor:pBox.trailingAnchor],
        [pv.heightAnchor constraintEqualToConstant:6],
        [pL.topAnchor constraintEqualToAnchor:pv.bottomAnchor constant:7],
        [pL.leadingAnchor constraintEqualToAnchor:pBox.leadingAnchor],
        [pL.bottomAnchor constraintEqualToAnchor:pBox.bottomAnchor],
        [cBtn.centerYAnchor constraintEqualToAnchor:pL.centerYAnchor],
        [cBtn.trailingAnchor constraintEqualToAnchor:pBox.trailingAnchor],
        [pL.trailingAnchor constraintLessThanOrEqualToAnchor:cBtn.leadingAnchor constant:-6]
    ]];
    [cBtn setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    box.progressBox = pBox;
    box.progressView = pv;
    box.progressLabel = pL;
    box.cancelBtn = cBtn;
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
        // 已成功授权且读取正常时复用进程级授权，避免每 3 秒重复调用 ensureSystemAccess
        BOOL accessOK = _lastGrantOK;
        if (!accessOK) {
            @try { accessOK = [eng ensureSystemAccess]; } @catch (__unused NSException *e) { accessOK = NO; }
            if (!accessOK && !_autoWarmTried) {
                _autoWarmTried = YES;
                @try {
                    [eng warmHotdogServices];
                    usleep(1000000);
                    accessOK = [eng ensureSystemAccess];
                } @catch (__unused NSException *e) {}
            }
        }

        NSDictionary *st1 = nil, *st2 = nil;
        @try {
            if (accessOK) {
                st1 = [eng statusWithSlot:@"1" carrierType:_manualType1];
                st2 = [eng statusWithSlot:@"2" carrierType:_manualType2];
                if (![st1[@"ov_readable"] boolValue] && ![st2[@"ov_readable"] boolValue]) {
                    accessOK = [eng ensureSystemAccess];
                    if (accessOK) {
                        st1 = [eng statusWithSystemGrantForSlot:@"1" carrierType:_manualType1];
                        st2 = [eng statusWithSystemGrantForSlot:@"2" carrierType:_manualType2];
                    }
                }
            } else {
                st1 = [eng statusWithSlot:@"1" carrierType:_manualType1];
                st2 = [eng statusWithSlot:@"2" carrierType:_manualType2];
            }
        } @catch (__unused NSException *e) {}
        _lastGrantOK = accessOK;

        __weak typeof(self) ws = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (!s) return;
            s->_refreshInFlight = NO;
            if (s->_isBusy) return;
            if (st1) [s applyStatus:st1 toSlot:@"1"];
            if (st2) [s applyStatus:st2 toSlot:@"2"];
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

    BOOL ready = [st[@"ok"] boolValue];
    BOOL ovRead = [st[@"ov_readable"] boolValue];
    NSString *newStatusText = ready ? @"已开启 5G/5GA" : (!ovRead ? @"读取中（点此刷新）" : @"未开启");
    UIColor *newColor = ready ? CBNGreen() : (!ovRead ? [UIColor systemOrangeColor] : CBNSub());
    NSString *newIcon = ready ? @"checkmark.circle.fill" : (!ovRead ? @"arrow.clockwise" : @"circle");

    BOOL changed = ![b.titleLabel.text isEqualToString:title] || ![b.statusLabel.text isEqualToString:newStatusText];
    UIImageSymbolConfiguration *stIc = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIFontWeightSemibold];
    void (^applyText)(void) = ^{
        b.titleLabel.text = title;
        b.statusIcon.image = [UIImage systemImageNamed:newIcon withConfiguration:stIc];
        b.statusIcon.tintColor = newColor;
        b.statusLabel.text = newStatusText;
        b.statusLabel.textColor = newColor;
    };
    if (changed && !UIAccessibilityIsReduceMotionEnabled()) {
        [UIView transitionWithView:b.cardView duration:0.20 options:(UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction) animations:applyText completion:nil];
    } else {
        applyText();
    }

    b.changeBtn.menu = [self carrierMenuForSlot:slot];

    NSString *ovVer = [st[@"ov_version"] isKindOfClass:[NSString class]] ? st[@"ov_version"] : @"";
    NSString *simMc = st[@"sim_mccmnc"] ?: @"";
    NSMutableString *sub = [NSMutableString string];
    if (ready) {
        if (ovVer.length) [sub appendString:ovVer];
        if (st[@"sa_switch_on"] != nil) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:([st[@"sa_switch_on"] boolValue] ? @"独立5G" : @"⚠️ 独立5G隐藏")];
        }
        if (st[@"vonr_on"] != nil) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:([st[@"vonr_on"] boolValue] ? @"VoNR" : @"VoNR隐藏")];
        }
        if (st[@"dir_locked"] != nil) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:([st[@"dir_locked"] boolValue] ? @"已锁" : @"⚠️ 未锁")];
        }
    } else {
        if (simMc.length) [sub appendFormat:@"识别码 %@", simMc];
        if (ovVer.length) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:ovVer];
        }
        if (!simMc.length && ovRead) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:@"未读到 SIM 码可点「更改」"];
        }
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

- (UIMenu *)carrierMenuForSlot:(NSString *)slot {
    NSString *manualNow = [self manualTypeForSlot:slot] ?: @"";
    NSString *cType = [eng normalizeCarrierType:(manualNow.length ? manualNow : nil) forSlot:slot];
    NSString *curPlmn = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]] ?: @"auto";
    __weak typeof(self) ws = self;

    NSArray *pairs = @[
        @[@"自动识别", @""],
        @[@"中国移动", @"cmcc"],
        @[@"中国联通", @"unicom"],
        @[@"中国电信", @"telecom"],
        @[@"中国广电", @"cbn"]
    ];
    NSMutableArray<UIAction *> *carrierActions = [NSMutableArray array];
    for (NSArray *pair in pairs) {
        NSString *title = pair[0], *val = pair[1];
        UIAction *act = [UIAction actionWithTitle:title image:nil identifier:nil handler:^(__kindof UIAction * _) {
            ViewController *s = ws;
            if (!s) return;
            [s setManualType:(val.length ? val : nil) forSlot:slot];
            dispatch_async(s->workQueue, ^{
                ViewController *s2 = ws;
                if (s2) [s2 refreshBothSlotsReadOnly];
            });
        }];
        act.state = [manualNow isEqualToString:val] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [carrierActions addObject:act];
    }

    NSMutableArray *entries = [NSMutableArray array];
    if ([cType isEqualToString:@"unicom"]) {
        [entries addObjectsFromArray:@[
            @[@"自动（跟随 SIM）", @"auto", @"unicom"],
            @[@"46001（常用）", @"46001", @"unicom"],
            @[@"46009", @"46009", @"unicom"],
            @[@"46006", @"46006", @"unicom"],
            @[@"46010", @"46010", @"unicom"]
        ]];
    } else if ([cType isEqualToString:@"cmcc"]) {
        [entries addObjectsFromArray:@[
            @[@"自动（推荐）", @"auto", @"cmcc"],
            @[@"46000", @"46000", @"cmcc"],
            @[@"46002", @"46002", @"cmcc"],
            @[@"46004", @"46004", @"cmcc"],
            @[@"46007", @"46007", @"cmcc"],
            @[@"46008", @"46008", @"cmcc"]
        ]];
    } else if ([cType isEqualToString:@"telecom"]) {
        [entries addObjectsFromArray:@[
            @[@"自动（默认 mnc011）", @"auto", @"telecom"],
            @[@"46011", @"46011", @"telecom"],
            @[@"46003", @"46003", @"telecom"],
            @[@"46005", @"46005", @"telecom"]
        ]];
    } else if ([cType isEqualToString:@"cbn"]) {
        [entries addObject:@[@"46015（固定）", @"auto", @"cbn"]];
    } else {
        [entries addObjectsFromArray:@[
            @[@"自动（跟随 SIM）", @"auto", @""],
            @[@"联通 46001", @"46001", @"unicom"],
            @[@"联通 46009", @"46009", @"unicom"],
            @[@"移动 46000", @"46000", @"cmcc"],
            @[@"移动 46002", @"46002", @"cmcc"],
            @[@"移动 46008", @"46008", @"cmcc"],
            @[@"电信 46011", @"46011", @"telecom"]
        ]];
    }
    NSMutableArray<UIAction *> *plmnActions = [NSMutableArray array];
    for (NSArray *e in entries) {
        NSString *baseTitle = e[0], *val = e[1], *ctRef = e[2];
        UIAction *act = [UIAction actionWithTitle:baseTitle image:nil identifier:nil handler:^(__kindof UIAction * _) {
            ViewController *s = ws;
            if (!s) return;
            [[NSUserDefaults standardUserDefaults] setObject:val forKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]];
            NSString *mType = [s manualTypeForSlot:slot];
            NSString *curTypeNow = [s->eng normalizeCarrierType:mType forSlot:slot];
            if (![val isEqualToString:@"auto"] && ctRef.length > 0 && mType.length && ![curTypeNow isEqualToString:ctRef]) {
                [s setManualType:ctRef forSlot:slot];
            }
            [[NSUserDefaults standardUserDefaults] synchronize];
            dispatch_async(s->workQueue, ^{
                ViewController *s2 = ws;
                if (s2) [s2 refreshBothSlotsReadOnly];
            });
            NSString *tipMsg = [val isEqualToString:@"auto"]
                ? @"已恢复为「自动」归属域。若需要生效，请点「开启 5G/5GA」写入并关机重启。"
                : [NSString stringWithFormat:@"已保存 PLMN %@ 并对齐 IMS 归属域。请点「开启 5G/5GA」写入并【手动关机再开机】测试。", val];
            [s showAlert:@"PLMN 设置已保存" msg:tipMsg];
        }];
        act.state = [val isEqualToString:curPlmn] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [plmnActions addObject:act];
    }

    UIImage *plmnIcon = [UIImage systemImageNamed:@"antenna.radiowaves.left.and.right"];
    NSString *plmnTitle = [NSString stringWithFormat:@"PLMN 归属域（%@）", [curPlmn isEqualToString:@"auto"] ? @"自动" : curPlmn];
    UIMenu *plmnMenu = [UIMenu menuWithTitle:plmnTitle image:plmnIcon identifier:nil options:0 children:plmnActions];
    UIMenu *carrierGroup = [UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:carrierActions];
    return [UIMenu menuWithTitle:[NSString stringWithFormat:@"卡 %@ 运营商与归属域", slot] children:@[carrierGroup, plmnMenu]];
}

#pragma mark - 开启 / 恢复 操作流（统一走 weakSelf + 共享权限等待）

- (void)setBusyUI:(BOOL)busy {
    _isBusy = busy;
    for (SimCardBox *b in @[_box1, _box2]) {
        b.installBtn.enabled = !busy;
        b.restoreBtn.enabled = !busy;
        b.changeBtn.enabled = !busy;
        if (!busy) {
            UIButtonConfiguration *icfg = b.installBtn.configuration;
            if (icfg.showsActivityIndicator) { icfg.showsActivityIndicator = NO; b.installBtn.configuration = icfg; }
            UIButtonConfiguration *rcfg = b.restoreBtn.configuration;
            if (rcfg.showsActivityIndicator) { rcfg.showsActivityIndicator = NO; b.restoreBtn.configuration = rcfg; }
            b.cancelBtn.hidden = YES;
            b.progressBox.hidden = YES;
        }
    }
}

- (void)onCancelAccessTapped {
    self.cancelAccessRequested = YES;
    SimCardBox *b = [self boxForSlot:_activeSlot];
    if (b) {
        b.cancelBtn.enabled = NO;
        b.progressLabel.text = @"正在取消…";
    }
}

- (void)setButtonSpinner:(UIButton *)btn spinning:(BOOL)spinning {
    UIButtonConfiguration *cfg = btn.configuration;
    if (!cfg) return;
    cfg.showsActivityIndicator = spinning;
    btn.configuration = cfg;
}

- (void)updateProgressOnMainForSlot:(NSString *)slot fraction:(float)fraction text:(NSString *)text showCancel:(BOOL)showCancel {
    SimCardBox *b = [self boxForSlot:slot];
    if (!b) return;
    b.progressBox.hidden = NO;
    b.cancelBtn.hidden = !showCancel;
    b.cancelBtn.enabled = showCancel && !self.cancelAccessRequested;
    float clamped = fmaxf(0.0f, fminf(1.0f, fraction));
    [b.progressView setProgress:clamped animated:YES];
    if (text.length) b.progressLabel.text = text;
}

- (void)onInstallTapped:(UIButton *)sender {
    if (_isBusy) return;
    NSString *slot = (sender.tag == 201) ? @"1" : @"2";
    NSString *cType = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    if ([cType isEqualToString:@"unknown"]) {
        [self showAlert:@"未识别运营商" msg:@"请先点卡片右上角「更改」指定移动 / 联通 / 电信 / 广电后再开启。"];
        return;
    }
    NSString *title = [eng carrierTitleForType:cType];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"开启卡 %@（%@）5G/5GA？", slot, title]
        message:@"写入前自动备份原配置，不改动另一张卡。完成后请【手动关机再开机】生效。"
        preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"立即开启" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        if (ws) [ws runSlotOperation:slot isRestore:NO type:cType];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onRestoreTapped:(UIButton *)sender {
    if (_isBusy) return;
    NSString *slot = (sender.tag == 301) ? @"1" : @"2";
    NSString *cType = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    NSString *title = [eng carrierTitleForType:cType];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"恢复卡 %@ 原生配置？", slot]
        message:[NSString stringWithFormat:@"只还原卡 %@（%@）的软链与配置，不回滚另一张卡。完成后请【手动关机再开机】。", slot, title ?: @""]
        preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"恢复本卡" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        if (ws) [ws runSlotOperation:slot isRestore:YES type:cType];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runSlotOperation:(NSString *)slot isRestore:(BOOL)isRestore type:(NSString *)cType {
    self.cancelAccessRequested = NO;
    self.inWritePhase = NO;
    [self setBusyUI:YES];
    _activeSlot = slot;
    SimCardBox *activeBox = [self boxForSlot:slot];
    [self setButtonSpinner:(isRestore ? activeBox.restoreBtn : activeBox.installBtn) spinning:YES];
    [self updateProgressOnMainForSlot:slot fraction:0.05f text:(isRestore ? @"准备申请恢复权限…" : @"准备申请系统权限…") showCancel:YES];

    __weak typeof(self) ws = self;
    if (!isRestore) {
        eng.progressHandler = ^(NSInteger step, NSInteger total, NSString *title) {
            dispatch_async(dispatch_get_main_queue(), ^{
                ViewController *s = ws;
                if (!s || !s->_isBusy) return;
                float ratio = (total > 0) ? ((float)step / (float)total) : 0.0f;
                [s updateProgressOnMainForSlot:slot fraction:(0.20f + 0.80f * ratio) text:title showCancel:NO];
            });
        };
    }

    dispatch_async(workQueue, ^{
        ViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->eng;
        @try {
            BOOL accessOK = SA_EnsureAccessWithCancel(engRef, 3, 15.0, ^BOOL{
                ViewController *sChk = ws;
                return !sChk || sChk.cancelAccessRequested;
            }, ^(NSInteger attempt) {
                float frac = 0.08f + 0.04f * (float)attempt;
                NSString *txt = [NSString stringWithFormat:@"申请系统权限 (%ld/3)…", (long)attempt];
                dispatch_async(dispatch_get_main_queue(), ^{
                    ViewController *sMain = ws;
                    if (sMain && sMain->_isBusy && !sMain.inWritePhase) {
                        [sMain updateProgressOnMainForSlot:slot fraction:frac text:txt showCancel:YES];
                    }
                });
            });

            if (!accessOK) {
                BOOL cancelled = sBg.cancelAccessRequested;
                NSString *stTxt = [engRef accessStatusText];
                if (!isRestore) {
                    [engRef log:(cancelled ? @"已取消权限申请，未改动任何文件" : @"❌ 未取得系统读写权限（%@），未改动任何文件"), stTxt];
                }
                dispatch_async(dispatch_get_main_queue(), ^{
                    ViewController *sMain = ws;
                    if (!sMain) return;
                    [sMain finishBusyAndRefresh];
                    if (cancelled) {
                        [sMain showAlert:@"已取消" msg:@"已取消申请权限，未对手机做任何改动。"];
                    } else if (isRestore) {
                        [sMain showAlert:@"恢复未执行" msg:[NSString stringWithFormat:@"未取得读写权限（%@），手机配置未改动。请稍等重试或重启手机。", stTxt]];
                    } else {
                        [sMain showAlert:@"未取得读写权限" msg:[NSString stringWithFormat:@"手机配置未被改动。\n\n状态：%@\n\n建议：保持前台亮屏、退出后台同类工具，稍等 10 秒重试或重启一次手机；仍卡住请点「日志 → 本次」分享排查。", stTxt]];
                    }
                });
                return;
            }

            sBg.inWritePhase = YES;
            if (isRestore) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    ViewController *sMain = ws;
                    if (sMain && sMain->_isBusy) {
                        [sMain updateProgressOnMainForSlot:slot fraction:0.40f text:@"正在校验并还原本卡配置…" showCancel:NO];
                    }
                });
            }

            NSError *err = nil;
            BOOL ok = isRestore
                ? [engRef restoreForSlot:slot carrierType:cType error:&err]
                : [engRef installForSlot:slot carrierType:cType error:&err];
            NSString *reason = err.localizedDescription ?: @"";

            dispatch_async(dispatch_get_main_queue(), ^{
                ViewController *sMain = ws;
                if (!sMain) return;
                [sMain finishBusyAndRefresh];
                UINotificationFeedbackGenerator *fb = [[UINotificationFeedbackGenerator alloc] init];
                [fb notificationOccurred:(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError)];
                if (isRestore) {
                    if (ok) {
                        [sMain showAlert:@"本卡已恢复原生配置"
                                     msg:[NSString stringWithFormat:@"卡 %@ 已还原，另一张卡配置未改动。\n\n请【手动关机再开机】生效。", slot]];
                    } else {
                        [sMain showAlert:@"恢复未完成" msg:(reason.length ? reason : @"未找到本卡备份，或权限未就绪。")];
                    }
                } else if (ok) {
                    [sMain showAlert:[NSString stringWithFormat:@"卡 %@ 写入成功", slot]
                                 msg:@"配置已写入并锁定。\n\n请【手动关机】等全黑 10 秒后再开机，并在「语音与数据」选「启用 5G」或「自动 5G」，等待约 1 分钟。"];
                } else {
                    [sMain showAlert:@"写入未完成"
                                 msg:[NSString stringWithFormat:@"原因：%@\n\n如提示已恢复原状则配置未被改坏。可点右上角「日志」分享排查。", reason.length ? reason : @"未知原因"]];
                }
            });
        } @catch (NSException *ex) {
            CBNTraceLog(@"runSlotOperation(%d) exception: %@", isRestore, ex.reason);
            dispatch_async(dispatch_get_main_queue(), ^{
                ViewController *sMain = ws;
                if (!sMain) return;
                [sMain finishBusyAndRefresh];
                [sMain showAlert:(isRestore ? @"恢复已中止" : @"操作已中止") msg:[NSString stringWithFormat:@"捕获异常（未闪退）：%@", ex.reason ?: @"未知"]];
            });
        }
    });
}

- (void)finishBusyAndRefresh {
    eng.progressHandler = nil;
    self.inWritePhase = NO;
    self.cancelAccessRequested = NO;
    [self setBusyUI:NO];
    [self refreshBackupCardSummary];
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        if (ws) [ws refreshBothSlotsReadOnly];
    });
}

- (void)refreshBackupCardSummary {
    if (!_backupSubLabel) return;
    NSDictionary *sum = [eng backupCardSummary];
    NSUInteger totalCnt = [sum[@"total"] unsignedIntegerValue];
    if (totalCnt == 0) {
        _backupSubLabel.text = @"点此创建备份，或使用官方纯净底稿兜底还原";
        return;
    }
    NSUInteger manualCnt = [sum[@"manual"] unsignedIntegerValue];
    NSString *latestAt = [sum[@"latestAt"] isKindOfClass:[NSString class]] ? sum[@"latestAt"] : @"";
    if (latestAt.length) {
        _backupSubLabel.text = [NSString stringWithFormat:@"共 %lu 份备份（手动 %lu）· 最近 %@",
            (unsigned long)totalCnt, (unsigned long)manualCnt, latestAt];
    } else {
        _backupSubLabel.text = [NSString stringWithFormat:@"共 %lu 份备份（手动 %lu）",
            (unsigned long)totalCnt, (unsigned long)manualCnt];
    }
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

- (void)showAlert:(NSString *)title msg:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

#pragma mark - 日志

- (void)onOpenLogs {
    [self.navigationController pushViewController:[[LogsViewController alloc] init] animated:YES];
}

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

@end
