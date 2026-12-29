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

#import <UIKit/UIKit.h>
#import "AppDelegate.h"
#import "CBNTrace.h"

__attribute__((used)) static const char kCBN5GCopyrightNotice[] =
    "iPhone 18 Config Assistant | Modified from iphone18promax5ga | "
    "Original Copyright (C) 2026 biglod <biglod@163.com> | "
    "https://github.com/biglod/iphone18promax5ga | "
    "Modifications Copyright (C) 2026 xiaowang | SPDX-License-Identifier: GPL-3.0-or-later";

int main(int argc, char * argv[]) {
    CBNTraceInit();
    CBNTraceLog(@"main() calling UIApplicationMain");
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class]));
    }
}
