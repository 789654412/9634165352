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

#import "SecondaryViewControllers.h"
#import "UIHelpers.h"
#import "StandaloneEngine.h"
#import <objc/message.h>

#pragma mark - 日志页（后台尾读 256 KB + 轻量语义高亮 + 液态玻璃卡片）

static NSAttributedString *SA_HighlightLogText(NSString *raw) {
    UIFont *font = [UIFont fontWithName:@"Menlo" size:11.5] ?: [UIFont systemFontOfSize:11.5];
    UIColor *defCol = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
        return dark ? [UIColor colorWithRed:0.88 green:0.93 blue:0.89 alpha:1.0]
                    : [UIColor colorWithRed:0.12 green:0.14 blue:0.18 alpha:1.0];
    }];
    UIColor *okCol = [UIColor systemGreenColor];
    UIColor *warnCol = [UIColor systemOrangeColor];
    UIColor *errCol = [UIColor systemRedColor];
    UIColor *headCol = [UIColor systemBlueColor];

    NSMutableAttributedString *out = [[NSMutableAttributedString alloc] init];
    NSDictionary *defAttrs = @{NSFontAttributeName: font, NSForegroundColorAttributeName: defCol};
    NSArray<NSString *> *lines = [raw componentsSeparatedByString:@"\n"];
    for (NSUInteger i = 0; i < lines.count; i++) {
        NSString *line = lines[i];
        NSString *withNL = (i + 1 < lines.count) ? [line stringByAppendingString:@"\n"] : line;
        UIColor *c = nil;
        if ([line containsString:@"❌"] || [line containsString:@"[CRASH"] || [line containsString:@"[UNCAUGHT"]) {
            c = errCol;
        } else if ([line containsString:@"⚠️"]) {
            c = warnCol;
        } else if ([line containsString:@"✅"]) {
            c = okCol;
        } else if ([line hasPrefix:@"══"] || [line hasPrefix:@"──"] || [line hasPrefix:@"====="]) {
            c = headCol;
        }
        NSDictionary *attrs = c ? @{NSFontAttributeName: font, NSForegroundColorAttributeName: c} : defAttrs;
        [out appendAttributedString:[[NSAttributedString alloc] initWithString:withNL attributes:attrs]];
    }
    return out;
}

static NSString *SA_ReadFileTailUTF8(NSString *path, unsigned long long maxBytes, unsigned long long *outSize, NSDate **outMTime, BOOL *outTruncated) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSDictionary *attrs = [fm attributesOfItemAtPath:path error:nil];
    if (!attrs) {
        if (outSize) *outSize = 0;
        if (outMTime) *outMTime = nil;
        if (outTruncated) *outTruncated = NO;
        return nil;
    }
    unsigned long long fSize = attrs.fileSize;
    if (outSize) *outSize = fSize;
    if (outMTime) *outMTime = attrs.fileModificationDate;
    if (fSize == 0) {
        if (outTruncated) *outTruncated = NO;
        return @"";
    }
    BOOL trunc = (fSize > maxBytes);
    if (outTruncated) *outTruncated = trunc;
    if (!trunc) {
        return [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
    }
    NSFileHandle *fh = [NSFileHandle fileHandleForReadingAtPath:path];
    if (!fh) return nil;
    [fh seekToFileOffset:(fSize - maxBytes)];
    NSData *tail = [fh readDataToEndOfFile];
    [fh closeFile];
    if (!tail.length) return @"";
    // 跳过截断处的半个 UTF-8 字符
    NSUInteger start = 0;
    const uint8_t *bytes = tail.bytes;
    while (start < tail.length && start < 4 && (bytes[start] & 0xC0) == 0x80) start++;
    NSData *clean = (start > 0) ? [tail subdataWithRange:NSMakeRange(start, tail.length - start)] : tail;
    NSString *s = [[NSString alloc] initWithData:clean encoding:NSUTF8StringEncoding];
    if (!s) s = [[NSString alloc] initWithData:clean encoding:NSISOLatin1StringEncoding];
    return s;
}

@implementation LogsViewController {
    UITextView *_tv;
    UISegmentedControl *_seg;
    UILabel *_metaLabel;
    NSTimer *_timer;
    NSArray<NSDictionary *> *_sources;
    dispatch_queue_t _ioQueue;
    NSString *_lastLoadedKey;
    BOOL _busyDiag;
    BOOL _loading;
    SA_AmbientBackdropView *_backdrop;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"运行日志";
    self.view.backgroundColor = [UIColor clearColor];
    _backdrop = SA_InstallAmbientBackdrop(self.view);
    _ioQueue = dispatch_queue_create("com.cbn5g.logs.io", DISPATCH_QUEUE_SERIAL);
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(onShareCurrentLog)];
    _sources = @[
        @{@"file": @"engine_log.txt"},
        @{@"file": @"exception_last.txt"}
    ];

    UIView *topWrap = [[UIView alloc] init];
    topWrap.backgroundColor = [UIColor clearColor];
    topWrap.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:topWrap];

    _seg = [[UISegmentedControl alloc] initWithItems:@[@"执行", @"异常"]];
    _seg.selectedSegmentIndex = 0;
    [_seg addTarget:self action:@selector(onSegChanged) forControlEvents:UIControlEventValueChanged];
    _seg.translatesAutoresizingMaskIntoConstraints = NO;

    _metaLabel = MKLabel(@"", 12, UIFontWeightMedium, CBNSub());
    _metaLabel.numberOfLines = 1;
    _metaLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;

    UIButton *bRefresh = MKCfgBtn(@"刷新", nil, NO, CBNBlue(), CBNBlue(), 14);
    [bRefresh.heightAnchor constraintEqualToConstant:38].active = YES;
    [bRefresh addTarget:self action:@selector(onRefreshBtn:) forControlEvents:UIControlEventTouchUpInside];

    UIButton *bCopy = MKCfgBtn(@"复制", nil, NO, CBNBlue(), CBNBlue(), 14);
    [bCopy.heightAnchor constraintEqualToConstant:38].active = YES;
    [bCopy addTarget:self action:@selector(onCopy) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[bRefresh, bCopy]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.distribution = UIStackViewDistributionFillEqually;
    row.spacing = 10;
    row.translatesAutoresizingMaskIntoConstraints = NO;

    for (UIView *v in @[_seg, _metaLabel, row]) [topWrap addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
        [topWrap.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [topWrap.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [topWrap.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_seg.topAnchor constraintEqualToAnchor:topWrap.topAnchor constant:10],
        [_seg.leadingAnchor constraintEqualToAnchor:topWrap.leadingAnchor constant:16],
        [_seg.trailingAnchor constraintEqualToAnchor:topWrap.trailingAnchor constant:-16],
        [_metaLabel.topAnchor constraintEqualToAnchor:_seg.bottomAnchor constant:10],
        [_metaLabel.leadingAnchor constraintEqualToAnchor:topWrap.leadingAnchor constant:16],
        [_metaLabel.trailingAnchor constraintEqualToAnchor:topWrap.trailingAnchor constant:-16],
        [row.topAnchor constraintEqualToAnchor:_metaLabel.bottomAnchor constant:8],
        [row.leadingAnchor constraintEqualToAnchor:topWrap.leadingAnchor constant:16],
        [row.trailingAnchor constraintEqualToAnchor:topWrap.trailingAnchor constant:-16],
        [row.bottomAnchor constraintEqualToAnchor:topWrap.bottomAnchor constant:-10]
    ]];

    SA_GlassCard *logCard = [[SA_GlassCard alloc] initWithRadius:22.0 interactive:NO];
    logCard.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:logCard];

    _tv = [[UITextView alloc] init];
    _tv.editable = NO;
    _tv.alwaysBounceVertical = YES;
    _tv.backgroundColor = [UIColor clearColor];
    _tv.textContainerInset = UIEdgeInsetsMake(14, 12, 16, 12);
    _tv.translatesAutoresizingMaskIntoConstraints = NO;
    [logCard.contentView addSubview:_tv];

    [NSLayoutConstraint activateConstraints:@[
        [logCard.topAnchor constraintEqualToAnchor:topWrap.bottomAnchor constant:6],
        [logCard.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-32],
        [logCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [logCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [_tv.topAnchor constraintEqualToAnchor:logCard.contentView.topAnchor],
        [_tv.bottomAnchor constraintEqualToAnchor:logCard.contentView.bottomAnchor],
        [_tv.leadingAnchor constraintEqualToAnchor:logCard.contentView.leadingAnchor],
        [_tv.trailingAnchor constraintEqualToAnchor:logCard.contentView.trailingAnchor]
    ]];

    UIButton *bLegal = [UIButton buttonWithType:UIButtonTypeSystem];
    [bLegal setTitle:@"版权与开源声明" forState:UIControlStateNormal];
    bLegal.titleLabel.font = [UIFont systemFontOfSize:11];
    [bLegal setTitleColor:[CBNSub() colorWithAlphaComponent:0.55] forState:UIControlStateNormal];
    bLegal.translatesAutoresizingMaskIntoConstraints = NO;
    [bLegal addTarget:self action:@selector(onOpenCopyright) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:bLegal];
    [NSLayoutConstraint activateConstraints:@[
        [bLegal.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-4],
        [bLegal.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [bLegal.heightAnchor constraintEqualToConstant:22]
    ]];
}

- (void)onOpenCopyright {
    [self.navigationController pushViewController:[[CopyrightViewController alloc] init] animated:YES];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadCurrentLogForce:YES];
    [_timer invalidate];
    __weak typeof(self) ws = self;
    _timer = [NSTimer scheduledTimerWithTimeInterval:1.5 repeats:YES block:^(NSTimer * _) {
        LogsViewController *s = ws;
        if (!s || s->_busyDiag) return;
        [s reloadCurrentLogForce:NO];
    }];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [_backdrop startAmbientMotion];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_timer invalidate];
    _timer = nil;
    [_backdrop stopAmbientMotion];
}

- (void)dealloc { [_timer invalidate]; }

- (void)onSegChanged {
    _lastLoadedKey = nil;
    [self reloadCurrentLogForce:YES];
}

- (void)onRefreshBtn:(id)sender {
    [self reloadCurrentLogForce:YES];
}

- (void)reloadCurrentLogForce:(BOOL)force {
    if (_loading) return;
    NSInteger idx = _seg.selectedSegmentIndex;
    if (idx < 0 || idx >= (NSInteger)_sources.count) return;
    NSString *fileName = _sources[idx][@"file"];
    NSString *lastKey = force ? nil : _lastLoadedKey;
    _loading = YES;

    __weak typeof(self) ws = self;
    dispatch_async(_ioQueue, ^{
        NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
        NSString *path = [docs stringByAppendingPathComponent:fileName];
        NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil];
        unsigned long long sz = attrs ? attrs.fileSize : 0;
        double mtime = attrs.fileModificationDate ? attrs.fileModificationDate.timeIntervalSince1970 : 0.0;
        NSString *curKey = [NSString stringWithFormat:@"%@|%llu|%.3f", fileName, sz, mtime];

        if (lastKey && [lastKey isEqualToString:curKey]) {
            dispatch_async(dispatch_get_main_queue(), ^{
                LogsViewController *s = ws;
                if (s) s->_loading = NO;
            });
            return;
        }

        BOOL trunc = NO;
        NSString *raw = SA_ReadFileTailUTF8(path, 256 * 1024, &sz, NULL, &trunc);
        if (!raw.length) {
            raw = @"（暂无内容，执行一次操作后这里会有记录）";
        } else if (trunc) {
            raw = [@"（文件较大，仅预览末尾 256 KB；点右上角分享可导出完整文件）\n\n" stringByAppendingString:raw];
        }
        NSAttributedString *attr = SA_HighlightLogText(raw);
        NSString *meta = (sz >= 1024)
            ? [NSString stringWithFormat:@"%@ · %.1f KB", fileName, (double)sz / 1024.0]
            : [NSString stringWithFormat:@"%@ · %llu B", fileName, sz];

        dispatch_async(dispatch_get_main_queue(), ^{
            LogsViewController *s = ws;
            if (!s) return;
            s->_loading = NO;
            if (s->_seg.selectedSegmentIndex != idx) return;
            BOOL wasEmpty = (s->_lastLoadedKey == nil);
            BOOL atBottom = (s->_tv.contentOffset.y + s->_tv.bounds.size.height >= s->_tv.contentSize.height - 80) || wasEmpty;
            s->_lastLoadedKey = curKey;
            s->_metaLabel.text = meta;
            s->_tv.attributedText = attr;
            if (atBottom && s->_tv.contentSize.height > s->_tv.bounds.size.height) {
                [s->_tv setContentOffset:CGPointMake(0, s->_tv.contentSize.height - s->_tv.bounds.size.height) animated:NO];
            }
        });
    });
}

- (void)onCopy {
    [UIPasteboard generalPasteboard].string = _tv.text ?: @"";
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"已复制" message:@"日志已复制到剪贴板，可直接粘贴发送。" preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onShareCurrentLog {
    NSDictionary *src = _sources[_seg.selectedSegmentIndex];
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *path = [docs stringByAppendingPathComponent:src[@"file"]];
    NSArray *items = [NSFileManager.defaultManager fileExistsAtPath:path]
        ? @[[NSURL fileURLWithPath:path]]
        : @[_tv.text ?: @""];
    UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
    av.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    [self presentViewController:av animated:YES completion:nil];
}

@end

#pragma mark - 安全备份管理页（UIListContentConfiguration + 语义图标 + 可取消权限等待）

@interface BackupManagerViewController ()
@property (atomic, assign) BOOL cancelRequested;
@end

@implementation BackupManagerViewController {
    StandaloneEngine *_eng;
    NSArray<NSDictionary *> *_manualBackups;
    NSArray<NSDictionary *> *_autoBackups;
    BOOL _busy;
    UIActivityIndicatorView *_spinner;
    SA_AmbientBackdropView *_backdrop;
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
    self.view.backgroundColor = [UIColor clearColor];
    self.tableView.backgroundColor = [UIColor clearColor];
    _backdrop = SA_MakeAmbientBackdropView();
    self.tableView.backgroundView = _backdrop;
    self.tableView.separatorColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
        return dark ? [UIColor colorWithWhite:1.0 alpha:0.14] : [UIColor colorWithWhite:0.0 alpha:0.08];
    }];
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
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

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [_backdrop startAmbientMotion];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_backdrop stopAmbientMotion];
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

- (void)setBusyState:(BOOL)busy title:(NSString *)title cancellable:(BOOL)cancellable {
    _busy = busy;
    if (!busy) self.cancelRequested = NO;
    self.navigationItem.hidesBackButton = busy;
    self.navigationController.interactivePopGestureRecognizer.enabled = !busy;
    self.tableView.userInteractionEnabled = !busy;
    if (busy) {
        self.title = title ?: @"处理中…";
        [_spinner startAnimating];
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:_spinner];
        if (cancellable) {
            self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"取消" style:UIBarButtonItemStylePlain target:self action:@selector(onCancelBusyTapped)];
        } else {
            self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"新建" style:UIBarButtonItemStyleDone target:self action:@selector(onCreateBackupTapped)];
            self.navigationItem.rightBarButtonItem.enabled = NO;
        }
    } else {
        self.title = @"安全备份与恢复";
        [_spinner stopAnimating];
        self.navigationItem.leftBarButtonItem = nil;
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"新建" style:UIBarButtonItemStyleDone target:self action:@selector(onCreateBackupTapped)];
        self.navigationItem.rightBarButtonItem.enabled = YES;
    }
}

- (void)onCancelBusyTapped {
    self.cancelRequested = YES;
    self.navigationItem.rightBarButtonItem.enabled = NO;
    self.title = @"正在取消…";
}

- (void)showSimpleAlert:(NSString *)title msg:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (BOOL)ensureAccessWithUI:(StandaloneEngine *)engRef {
    __weak typeof(self) ws = self;
    return SA_EnsureAccessWithCancel(engRef, 3, 15.0, ^BOOL{
        BackupManagerViewController *s = ws;
        return !s || s.cancelRequested;
    }, ^(NSInteger attempt) {
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (s && s->_busy && !s.cancelRequested) {
                s.title = [NSString stringWithFormat:@"申请权限 (%ld/3)…", (long)attempt];
            }
        });
    });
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
    self.cancelRequested = NO;
    [self setBusyState:YES title:@"正在备份…" cancellable:YES];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        BOOL okA = [sBg ensureAccessWithUI:engRef];
        BOOL cancelled = sBg.cancelRequested;
        NSDictionary *created = nil;
        NSError *err = nil;
        if (!okA) {
            err = [NSError errorWithDomain:@"SAGA" code:1001 userInfo:@{NSLocalizedDescriptionKey: cancelled ? @"已取消操作。" : @"暂时未获取系统目录读取权限，请保持屏幕常亮后重试。"}];
        } else {
            @try { created = [engRef createManualBackupWithNote:note error:&err]; }
            @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"备份异常"}]; }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil cancellable:NO];
            [s reloadBackups];
            if (created) {
                [s showSimpleAlert:@"安全备份成功 ✅"
                               msg:[NSString stringWithFormat:@"备注：%@\n软链：%@ 条 · Overlay：%@ 个 · 素材：%@ 个\n已通过 SHA-256 完整性校验，保存在 Documents/SafeBackups。",
                                    created[@"title"] ?: @"手动备份", created[@"linkCount"] ?: @0, created[@"overlayCount"] ?: @0, created[@"extraFileCount"] ?: @0]];
            } else {
                [s showSimpleAlert:(cancelled ? @"已取消" : @"备份未完成") msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)onImportBackupTapped {
    if (_busy) return;
    @try {
        UIDocumentPickerViewController *picker = nil;
        Class utCls = NSClassFromString(@"UTType");
        SEL typeSel = NSSelectorFromString(@"typeWithIdentifier:");
        SEL initSel = NSSelectorFromString(@"initForOpeningContentTypes:asCopy:");
        if (utCls && [utCls respondsToSelector:typeSel] && [UIDocumentPickerViewController instancesRespondToSelector:initSel]) {
            id tJson = ((id (*)(id, SEL, id))objc_msgSend)(utCls, typeSel, @"public.json");
            id tData = ((id (*)(id, SEL, id))objc_msgSend)(utCls, typeSel, @"public.data");
            if (tJson && tData) {
                picker = ((id (*)(id, SEL, id, BOOL))objc_msgSend)([UIDocumentPickerViewController alloc], initSel, @[tJson, tData], YES);
            }
        }
        if (!picker) {
            picker = [[UIDocumentPickerViewController alloc] initWithDocumentTypes:@[@"public.json", @"public.data"] inMode:UIDocumentPickerModeImport];
        }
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
    [self setBusyState:YES title:@"正在导入…" cancellable:NO];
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
            [s setBusyState:NO title:nil cancellable:NO];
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
    if (section == 2) return @"每次恢复或兜底前自动保存安全点；原始基线受保护不可删除，兼容旧版手动备份。";
    return nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 4;
    if (section == 1) return MAX((NSInteger)1, (NSInteger)_manualBackups.count);
    return MAX((NSInteger)1, (NSInteger)_autoBackups.count);
}

- (NSDictionary *)backupForIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 1 && _manualBackups.count > 0) return _manualBackups[indexPath.row];
    if (indexPath.section == 2 && _autoBackups.count > 0) return _autoBackups[indexPath.row];
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"ModernCell"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ModernCell"];

    UIListContentConfiguration *cfg = [UIListContentConfiguration subtitleCellConfiguration];
    cfg.textToSecondaryTextVerticalPadding = 3.0;
    cfg.imageProperties.reservedLayoutSize = CGSizeMake(24, 24);
    UIImageSymbolConfiguration *ic = [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIFontWeightSemibold];

    if (indexPath.section == 0) {
        NSArray *titles = @[@"立即创建安全备份", @"导入外部备份", @"官方纯净底稿（兜底）", @"清理旧自动快照"];
        NSArray *subs = @[
            @"保存双卡软链、全部 Overlay 与四家 PRI（SHA-256 校验）",
            @"导入 .cbnbackup.json 备份包",
            @"常规还原或强力重置（不依赖旧备份）",
            @"保留原始基线、全部手动备份与最近 3 份自动快照"
        ];
        NSArray *syms = @[@"plus.circle.fill", @"square.and.arrow.down.fill", @"arrow.triangle.2.circlepath.circle.fill", @"trash.circle.fill"];
        NSArray *colors = @[CBNBlue(), [UIColor systemIndigoColor], [UIColor systemOrangeColor], [UIColor systemTealColor]];

        cfg.text = titles[indexPath.row];
        cfg.textProperties.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
        cfg.textProperties.color = CBNBlue();
        cfg.secondaryText = subs[indexPath.row];
        cfg.secondaryTextProperties.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
        cfg.secondaryTextProperties.color = CBNSub();
        cfg.secondaryTextProperties.numberOfLines = 0;
        cfg.image = [UIImage systemImageNamed:syms[indexPath.row] withConfiguration:ic];
        cfg.imageProperties.tintColor = colors[indexPath.row];
        cell.contentConfiguration = cfg;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        return cell;
    }

    NSDictionary *bk = [self backupForIndexPath:indexPath];
    if (!bk) {
        cfg.text = (indexPath.section == 1) ? @"暂无手动安全备份" : @"暂无自动快照或原始基线";
        cfg.textProperties.font = [UIFont systemFontOfSize:14 weight:UIFontWeightRegular];
        cfg.textProperties.color = CBNSub();
        cfg.image = [UIImage systemImageNamed:@"tray" withConfiguration:ic];
        cfg.imageProperties.tintColor = [UIColor tertiaryLabelColor];
        cell.contentConfiguration = cfg;
        cell.accessoryType = UITableViewCellAccessoryNone;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }

    NSString *kind = bk[@"kind"] ?: @"auto";
    NSString *symName = @"clock";
    UIColor *symColor = CBNSub();
    NSString *kindTag = @"自动快照";
    if ([kind isEqualToString:@"baseline"]) {
        symName = @"shield.lefthalf.filled";
        symColor = CBNGreen();
        kindTag = @"原始基线";
    } else if ([kind isEqualToString:@"manual"]) {
        symName = @"bookmark.fill";
        symColor = CBNBlue();
        kindTag = @"手动备份";
    } else if ([kind isEqualToString:@"pre_restore"]) {
        symName = @"clock.arrow.circlepath";
        symColor = [UIColor systemOrangeColor];
        kindTag = @"恢复前安全点";
    }

    cfg.text = bk[@"title"] ?: bk[@"id"] ?: @"备份";
    cfg.textProperties.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    cfg.textProperties.color = CBNInk();
    cfg.image = [UIImage systemImageNamed:symName withConfiguration:ic];
    cfg.imageProperties.tintColor = symColor;

    NSString *szStr = [self formatBytes:[bk[@"totalBytes"] unsignedLongLongValue]];
    NSMutableString *detail = [NSMutableString stringWithFormat:@"%@ · %@ · %@\n软链 %@ · Overlay %@ · 素材 %@",
        kindTag, bk[@"createdAt"] ?: @"", szStr, bk[@"linkCount"] ?: @0, bk[@"overlayCount"] ?: @0, bk[@"extraFileCount"] ?: @0];
    NSString *appVer = [bk[@"appVersion"] isKindOfClass:[NSString class]] ? bk[@"appVersion"] : @"";
    if (appVer.length) [detail appendFormat:@" · v%@", appVer];
    if ([bk[@"isLegacyBaseline"] boolValue]) [detail appendString:@" · 旧版基线(可能已被旧版改动)"];
    if (![bk[@"hasDirMeta"] boolValue]) [detail appendString:@" · 旧版兼容"];
    if (![bk[@"canDelete"] boolValue]) [detail appendString:@" · 受保护"];

    cfg.secondaryText = detail;
    cfg.secondaryTextProperties.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    cfg.secondaryTextProperties.color = CBNSub();
    cfg.secondaryTextProperties.numberOfLines = 0;

    cell.contentConfiguration = cfg;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    return cell;
}

- (void)tableView:(UITableView *)tableView willDisplayCell:(UITableViewCell *)cell forRowAtIndexPath:(NSIndexPath *)indexPath {
    cell.backgroundColor = SA_GlassTableCellBg();
    UIView *selBg = [[UIView alloc] init];
    selBg.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
        return dark ? [UIColor colorWithWhite:1.0 alpha:0.18] : [UIColor colorWithWhite:0.0 alpha:0.06];
    }];
    cell.selectedBackgroundView = selBg;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (_busy) return;
    if (indexPath.section == 0) {
        UITableViewCell *anchor = [tableView cellForRowAtIndexPath:indexPath];
        if (indexPath.row == 0) [self onCreateBackupTapped];
        else if (indexPath.row == 1) [self onImportBackupTapped];
        else if (indexPath.row == 2) [self onOfficialFallbackTapped:anchor];
        else [self onCleanupAutoBackupsTapped];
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
    [self setBusyState:YES title:@"校验中…" cancellable:NO];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        NSDictionary *ver = [sBg->_eng verifyBackupAtPath:path];
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil cancellable:NO];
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
    self.cancelRequested = NO;
    [self setBusyState:YES title:@"正在恢复…" cancellable:YES];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        BOOL okA = [sBg ensureAccessWithUI:engRef];
        BOOL cancelled = sBg.cancelRequested;
        BOOL ok = NO;
        NSError *err = nil;
        if (!okA) {
            err = [NSError errorWithDomain:@"SAGA" code:1001 userInfo:@{NSLocalizedDescriptionKey: cancelled ? @"已取消恢复，未做任何改动。" : @"暂时未获取系统目录写入权限，未做任何改动。"}];
        } else {
            @try { ok = [engRef restoreFromBackupPath:path error:&err]; }
            @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"恢复异常"}]; }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil cancellable:NO];
            [s reloadBackups];
            if (ok) {
                [s showSimpleAlert:@"恢复完成 ✅"
                               msg:[NSString stringWithFormat:@"已还原备份「%@」，恢复前状态已自动保存为 pre_restore_* 安全点。\n\n请【手动关机再开机】使配置生效。", title]];
            } else {
                [s showSimpleAlert:(cancelled ? @"已取消" : @"恢复未完成") msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)runExportBackupAtPath:(NSString *)path anchorView:(UIView *)anchor {
    [self setBusyState:YES title:@"打包导出…" cancellable:NO];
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
            [s setBusyState:NO title:nil cancellable:NO];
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

- (void)onOfficialFallbackTapped:(UIView *)anchor {
    if (_busy) return;
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"官方纯净底稿（兜底）"
                                                                  message:@"旧版基线被 1.3.4～1.3.9 或其他工具污染时使用。不依赖历史备份，写回官方 74.0.2 原生参数。"
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;
    for (NSString *sl in @[@"1", @"2"]) {
        NSString *ct = [_eng normalizeCarrierType:nil forSlot:sl];
        if (![@[@"cbn", @"cmcc", @"unicom", @"telecom"] containsObject:ct]) continue;
        NSString *cTitle = [_eng carrierTitleForType:ct];
        NSString *itemTitle = [NSString stringWithFormat:@"卡 %@ · %@", sl, cTitle];
        [sheet addAction:[UIAlertAction actionWithTitle:itemTitle style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            [ws chooseFallbackModeForCarrierType:ct slot:sl title:itemTitle anchorView:anchor];
        }]];
    }
    NSArray *manualItems = @[
        @[@"中国移动（全部匹配）", @"cmcc"],
        @[@"中国联通（全部匹配）", @"unicom"],
        @[@"中国电信（全部匹配）", @"telecom"],
        @[@"中国广电（全部匹配）", @"cbn"]
    ];
    for (NSArray *pair in manualItems) {
        NSString *label = pair[0], *ct = pair[1];
        [sheet addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            [ws chooseFallbackModeForCarrierType:ct slot:nil title:label anchorView:anchor];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = anchor ?: self.view;
    sheet.popoverPresentationController.sourceRect = anchor ? anchor.bounds : self.view.bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)chooseFallbackModeForCarrierType:(NSString *)cType slot:(nullable NSString *)slot title:(NSString *)title anchorView:(UIView *)anchor {
    UIAlertController *mode = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"选择重置方式 · %@", title]
                                                                 message:@"建议先用「常规还原」；仅在重启后仍无效时再用「强力重置」。"
                                                          preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;
    [mode addAction:[UIAlertAction actionWithTitle:@"常规还原（推荐，保留卡贴软链）" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws confirmOfficialFallbackForCarrierType:cType slot:slot title:title deepReset:NO];
    }]];
    [mode addAction:[UIAlertAction actionWithTitle:@"强力重置（清除自建目录与死软链）" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        [ws confirmOfficialFallbackForCarrierType:cType slot:slot title:title deepReset:YES];
    }]];
    [mode addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    mode.popoverPresentationController.sourceView = anchor ?: self.view;
    mode.popoverPresentationController.sourceRect = anchor ? anchor.bounds : self.view.bounds;
    [self presentViewController:mode animated:YES completion:nil];
}

- (void)confirmOfficialFallbackForCarrierType:(NSString *)cType slot:(nullable NSString *)slot title:(NSString *)title deepReset:(BOOL)deep {
    NSString *head = deep ? [NSString stringWithFormat:@"强力重置「%@」？", title] : [NSString stringWithFormat:@"常规还原「%@」？", title];
    NSString *msg = deep
        ? @"执行前会自动保存安全点。将先写回官方 74.0.2 参数、解锁目录，再清除本工具自建的 PRI 目录与失效/自建 prefs 软链。\n\n美版有锁卡贴机慎用（若卡贴失效需进卡贴菜单重刷）。完成后需【手动关机再开机】。"
        : @"执行前会自动保存安全点（可随时反悔）。还原后将写回官方 74.0.2 参数、归位被误指到自建目录的软链并解锁目录（保留卡贴原有其它软链）。\n\n完成后需【手动关机再开机】生效。";
    UIAlertController *a = [UIAlertController alertControllerWithTitle:head message:msg preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:(deep ? @"确认强力重置" : @"确认还原") style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        [ws runOfficialFallbackForCarrierType:cType slot:slot title:title deepReset:deep];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runOfficialFallbackForCarrierType:(NSString *)cType slot:(nullable NSString *)slot title:(NSString *)title deepReset:(BOOL)deep {
    self.cancelRequested = NO;
    [self setBusyState:YES title:(deep ? @"强力重置中…" : @"官方兜底恢复中…") cancellable:YES];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        BOOL okA = [sBg ensureAccessWithUI:engRef];
        BOOL cancelled = sBg.cancelRequested;
        BOOL ok = NO;
        NSError *err = nil;
        if (!okA) {
            err = [NSError errorWithDomain:@"SAGA" code:1001 userInfo:@{NSLocalizedDescriptionKey: cancelled ? @"已取消操作，未做任何改动。" : @"暂时未获取系统目录写入权限，未做任何改动。"}];
        } else {
            @try {
                ok = deep
                    ? [engRef deepResetCarrierForType:cType slot:slot error:&err]
                    : [engRef restoreOfficialCleanFallbackForCarrierType:cType slot:slot error:&err];
            } @catch (NSException *ex) {
                err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"兜底恢复异常"}];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil cancellable:NO];
            [s reloadBackups];
            if (ok) {
                NSString *okTitle = deep ? @"强力重置完成 ✅" : @"官方兜底恢复完成 ✅";
                NSString *okMsg = deep
                    ? [NSString stringWithFormat:@"已完成「%@」强力重置并保存安全点。\n\n请【手动关机再开机】，让系统重建配置后再决定是否重开 5G/5GA。", title]
                    : [NSString stringWithFormat:@"已将「%@」还原为官方 74.0.2 原生参数并解锁目录（已保存安全点）。\n\n请【手动关机再开机】生效；如需重开 5G/5GA，重启后再点「开启 5G/5GA」。", title];
                [s showSimpleAlert:okTitle msg:okMsg];
            } else {
                [s showSimpleAlert:(cancelled ? @"已取消" : (deep ? @"强力重置未完成" : @"官方兜底恢复未完成")) msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)onCleanupAutoBackupsTapped {
    if (_busy) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"清理旧自动快照？"
                                                              message:@"将删除较早的自动快照（install_* / pre_restore_*），始终保留原始基线、全部手动备份和最近 3 份自动快照。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"立即清理" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        BackupManagerViewController *s0 = ws;
        if (!s0) return;
        [s0 setBusyState:YES title:@"清理中…" cancellable:NO];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            BackupManagerViewController *sBg = ws;
            if (!sBg) return;
            NSError *err = nil;
            NSDictionary *res = [sBg->_eng cleanupOldAutoBackupsKeepRecent:3 error:&err];
            dispatch_async(dispatch_get_main_queue(), ^{
                BackupManagerViewController *s = ws;
                if (!s) return;
                [s setBusyState:NO title:nil cancellable:NO];
                [s reloadBackups];
                if ([res[@"ok"] boolValue]) {
                    NSUInteger rm = [res[@"removed"] unsignedIntegerValue];
                    unsigned long long freed = [res[@"freedBytes"] unsignedLongLongValue];
                    NSString *msg = (rm == 0)
                        ? @"当前自动快照不超过 3 份，无需清理。"
                        : [NSString stringWithFormat:@"已清理 %lu 份旧自动快照，释放 %@。", (unsigned long)rm, [s formatBytes:freed]];
                    [s showSimpleAlert:@"清理完成" msg:msg];
                } else {
                    [s showSimpleAlert:@"清理未完成" msg:(err.localizedDescription ?: @"请稍后重试")];
                }
            });
        });
    }]];
    [self presentViewController:a animated:YES completion:nil];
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

#pragma mark - 版权与开源声明页

@implementation CopyrightViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"版权与开源声明";
    self.view.backgroundColor = CBNBg();

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];

    UIView *card = [[UIView alloc] init];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.backgroundColor = [UIColor colorWithRed:1.0 green:1.0 blue:1.0 alpha:0.92];
    card.layer.cornerRadius = 16;
    card.layer.borderWidth = 0.5;
    card.layer.borderColor = [UIColor colorWithRed:0.78 green:0.82 blue:0.90 alpha:1.0].CGColor;
    [scroll addSubview:card];
    [NSLayoutConstraint activateConstraints:@[
        [card.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:20],
        [card.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor constant:16],
        [card.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor constant:-16],
        [card.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-20]
    ]];

    UILabel *title = [[UILabel alloc] init];
    title.text = @"iPhone 18 配置助手";
    title.font = [UIFont systemFontOfSize:20 weight:UIFontWeightSemibold];
    title.textColor = CBNInk();
    title.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *body = [[UILabel alloc] init];
    body.numberOfLines = 0;
    body.font = [UIFont systemFontOfSize:13];
    body.textColor = CBNInk();
    body.translatesAutoresizingMaskIntoConstraints = NO;
    body.text = @"本软件基于 iphone18promax5ga（运营商 5GA 助手）修改而来。\n\n"
        @"原著作权人：biglod <biglod@163.com>\n"
        @"官方仓库：https://github.com/biglod/iphone18promax5ga\n"
        @"原许可证：GNU GPL v3.0-or-later\n\n"
        @"修改者：xiaowang\n"
        @"修改日期：2026-12-29\n"
        @"修改说明：详见随包 MODIFICATIONS.txt\n"
        @"本修改版不代表原作者 biglod 开发、授权或背书。\n\n"
        @"开源协议：GNU General Public License v3.0-or-later（全文见随包 LICENSE）\n"
        @"依据 GPL-3.0 第 4–6 条，分发本软件须保留原版权与许可声明、标注改动并提供对应源代码。\n\n"
        @"第三方组件署名（详见随包 NOTICE.txt）：\n"
        @"· hotd0g — Simon Münch (@lostfnm)，GPL-3.0-or-later\n"
        @"· worse_query / WQ Files (WQAccess) — Taj C (@forcequitOS)，GPL-3.0-or-later\n\n"
        @"本软件按「原样」提供，不附带任何担保。";

    [card addSubview:title];
    [card addSubview:body];
    [NSLayoutConstraint activateConstraints:@[
        [title.topAnchor constraintEqualToAnchor:card.topAnchor constant:20],
        [title.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:18],
        [title.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-18],
        [body.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:14],
        [body.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:18],
        [body.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-18],
        [body.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-20]
    ]];
}

@end
