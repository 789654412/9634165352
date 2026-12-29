#!/bin/bash
set -e

# 构建要求：macOS + Xcode（含 iOS SDK）
# 若存在作者自带 toolchain/ 则优先使用；否则自动回退到系统 Xcode 工具链。
WORK="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$WORK"
BUILD="$WORK/standalone_build_121"

USE_BUNDLED_TOOLCHAIN=0
LLVM=""
BUILTIN_INC=""
LLD_DIR=""
SDK=""
SDK_VERSION=""

if [ -x "$WORK/toolchain/llvm17/bin/clang" ] && [ -d "$WORK/toolchain/darwin_bin" ]; then
  LLVM="$WORK/toolchain/llvm17/bin/clang"
  BUILTIN_INC="$WORK/toolchain/llvm17/lib/clang/17/include"
  LLD_DIR="$WORK/toolchain/darwin_bin"
  if [ -d "$WORK/toolchain/sdks/iPhoneOS16.5.sdk" ]; then
    SDK="$WORK/toolchain/sdks/iPhoneOS16.5.sdk"
  elif [ -d "$WORK/toolchain/iPhoneOS16.5.sdk" ]; then
    SDK="$WORK/toolchain/iPhoneOS16.5.sdk"
  fi
  if [ -n "$SDK" ]; then
    USE_BUNDLED_TOOLCHAIN=1
    SDK_VERSION="16.5"
  fi
fi

if [ "$USE_BUNDLED_TOOLCHAIN" -eq 0 ]; then
  command -v xcrun >/dev/null 2>&1 || {
    echo "错误：未找到作者自带 toolchain/，且系统没有 xcrun（请在 macOS + Xcode 下运行）。" >&2
    exit 1
  }
  LLVM="$(xcrun --find clang)"
  SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
  SDK_VERSION="$(xcrun --sdk iphoneos --show-sdk-version)"
fi

echo "Using compiler: $LLVM"
echo "Using SDK: $SDK"
test -d "$SDK"

OUT="$BUILD/out"
APP="$OUT/Payload/CBN5GTool.app"
OBJ="$BUILD/obj"
rm -rf "$OUT" "$OBJ"
mkdir -p "$APP" "$OBJ"

COMMON_FLAGS=(
  -target arm64-apple-ios15.0
  -isysroot "$SDK"
  -O2
  -Wall
  -Wno-deprecated-declarations
  -Wno-unused-variable
  -Wno-unused-function
  -Wno-incompatible-pointer-types
  -Wno-arc-performSelector-leaks
  -Wno-incomplete-implementation
  -Wno-missing-prototypes
  -I"$SRC/CBN5GTool"
  -I"$SRC/Vendor/WQAccess"
)

if [ -d "$WORK/stub_include" ]; then
  COMMON_FLAGS+=(-I"$WORK/stub_include")
fi
if [ -n "$BUILTIN_INC" ] && [ -d "$BUILTIN_INC" ]; then
  COMMON_FLAGS+=(-isystem "$BUILTIN_INC")
fi

echo "=== Compiling App sources (ARC) ==="
for name in main CBNTrace CBNLicense CBNCustomUI AppDelegate SceneDelegate UIHelpers SecondaryViewControllers ViewController StandaloneEngine StandaloneEngine+Diagnostics; do
  echo "-> $name.m"
  "$LLVM" "${COMMON_FLAGS[@]}" -Werror=unused-property-ivar -fobjc-arc -c "$SRC/CBN5GTool/$name.m" -o "$OBJ/$name.o"
done

echo "=== Compiling WQAccess library sources (ARC) ==="
"$LLVM" "${COMMON_FLAGS[@]}" -fobjc-arc -c "$SRC/Vendor/WQAccess/WQCore.m" -o "$OBJ/WQCore.o"
"$LLVM" "${COMMON_FLAGS[@]}" -fobjc-arc -c "$SRC/Vendor/WQAccess/WQLocalization.m" -o "$OBJ/WQLocalization.o"
for name in WQAccess WQHotdog WQLaunchServices; do
  echo "-> $name.m (-fobjc-arc)"
  "$LLVM" "${COMMON_FLAGS[@]}" -fobjc-arc -c "$SRC/Vendor/WQAccess/$name.m" -o "$OBJ/$name.o"
done

echo "=== Linking arm64 Mach-O ==="
LINK_FLAGS=()
if [ -n "$LLD_DIR" ] && [ -x "$LLD_DIR/ld64.lld" ]; then
  LINK_FLAGS+=(-fuse-ld=lld -B"$LLD_DIR")
fi
"$LLVM" \
  -target arm64-apple-ios15.0 \
  -isysroot "$SDK" \
  "${LINK_FLAGS[@]}" \
  -Wl,-platform_version,ios,15.0,"$SDK_VERSION" \
  -Wl,-dead_strip \
  "$OBJ/main.o" "$OBJ/CBNTrace.o" "$OBJ/CBNLicense.o" "$OBJ/CBNCustomUI.o" "$OBJ/AppDelegate.o" "$OBJ/SceneDelegate.o" "$OBJ/UIHelpers.o" "$OBJ/SecondaryViewControllers.o" "$OBJ/ViewController.o" "$OBJ/StandaloneEngine.o" "$OBJ/StandaloneEngine+Diagnostics.o" \
  "$OBJ/WQCore.o" "$OBJ/WQAccess.o" "$OBJ/WQHotdog.o" "$OBJ/WQLaunchServices.o" "$OBJ/WQLocalization.o" \
  -framework UIKit -framework Foundation -framework CoreTelephony -framework Security -framework QuartzCore -framework CoreGraphics \
  -lsqlite3 -lobjc -lSystem \
  -o "$APP/CBN5GTool"

chmod +x "$APP/CBN5GTool"

python3 - "$SRC/CBN5GTool/Info.plist" "$APP/Info.plist" <<'PY'
import sys, plistlib
src, dst = sys.argv[1], sys.argv[2]
d = plistlib.load(open(src, "rb"))
d["CFBundleExecutable"] = "CBN5GTool"
d["CFBundleIdentifier"] = "com.xiaowang.18ipcc"
d["CFBundleDisplayName"] = "iPhone 18 配置助手"
d["CFBundleName"] = "iPhone 18 配置助手"
d["CFBundleShortVersionString"] = "1.0.0"
d["CFBundleVersion"] = "1"
d["MinimumOSVersion"] = "15.0"
d["DTPlatformName"] = "iphoneos"
plistlib.dump(d, open(dst, "wb"), fmt=plistlib.FMT_XML)
PY
printf "APPL????" > "$APP/PkgInfo"

python3 - "$SRC/Resources" "$APP" <<'PY'
import sys, os, shutil
src, app = sys.argv[1], sys.argv[2]
copied = []
for f in sorted(os.listdir(src)):
    if f.endswith((".plist", ".der.pri", ".jpg", ".png")):
        shutil.copy2(os.path.join(src, f), os.path.join(app, f))
        copied.append(f)
for f in ["LICENSE", "NOTICE.txt", "MODIFICATIONS.txt"]:
    src_legal = os.path.join(os.path.dirname(src), f)
    if os.path.isfile(src_legal):
        shutil.copy2(src_legal, os.path.join(app, f))
        copied.append(f)
print("Copied resources:", len(copied), copied)
PY

IPA_OUT="$BUILD/iPhone18Config_1.0.0_unsigned.ipa"
python3 - "$OUT" "$IPA_OUT" <<'PY'
import sys, zipfile, os, hashlib
out_dir, out_ipa = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(out_ipa, "w", zipfile.ZIP_DEFLATED) as zf:
    for r, ds, fs in os.walk(os.path.join(out_dir, "Payload")):
        for f in sorted(fs):
            full = os.path.join(r, f)
            arc = os.path.relpath(full, out_dir).replace(os.sep, "/")
            zi = zipfile.ZipInfo.from_file(full, arc)
            zi.external_attr = (0o755 if f == "CBN5GTool" else 0o644) << 16
            with open(full, "rb") as fp:
                zf.writestr(zi, fp.read(), compress_type=zipfile.ZIP_DEFLATED)
b = open(out_ipa, "rb").read()
print("IPA built:", out_ipa, "size:", len(b), "sha256:", hashlib.sha256(b).hexdigest())
PY

python3 - "$APP" <<'PY'
import sys, struct, plistlib, os
app = sys.argv[1]
b = open(os.path.join(app, "CBN5GTool"), "rb").read()
magic, cputype, cpusub, ftype = struct.unpack("<IIII", b[:16])
print(f"Mach-O: magic={hex(magic)} cputype={hex(cputype)} filetype={ftype} size={len(b)}")
assert magic == 0xfeedfacf and cputype == 0x100000c
pl = plistlib.load(open(os.path.join(app, "Info.plist"), "rb"))
print("App version:", pl["CFBundleShortVersionString"], "build:", pl["CFBundleVersion"])
assert pl["CFBundleIdentifier"] == "com.xiaowang.18ipcc"
assert pl["CFBundleDisplayName"] == "iPhone 18 配置助手"
assert pl["CFBundleShortVersionString"] == "1.0.0" and pl["CFBundleVersion"] == "1"
for f in ["cmcc_pri.der.pri", "cmcc_sig_common.plist", "cmcc_sig_override.plist", "cmcc_official_base.plist",
          "unicom_pri.der.pri", "telecom_pri.der.pri", "cbn_official_6162.der.pri",
          "cmcc_official_742_clean.plist", "unicom_official_742_clean.plist", "telecom_official_742_clean.plist"]:
    assert os.path.isfile(os.path.join(app, f)), "Missing resource: " + f
print("All required resources verified in .app bundle.")
PY
