#!/bin/bash
# 构建 随手+ 并组装成 dist/随手+.app（ad-hoc 签名，仅本机使用）
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BIN_NAME="ClipNest"          # SwiftPM 可执行文件名（内部名）
APP_BUNDLE="随手+.app"        # 用户看到的应用名
DIST="$ROOT/dist"
APP="$DIST/$APP_BUNDLE"

swift build -c release --disable-sandbox --package-path "$ROOT"
BIN_DIR="$(swift build -c release --disable-sandbox --package-path "$ROOT" --show-bin-path)"
BIN="$BIN_DIR/$BIN_NAME"
if [ ! -x "$BIN" ]; then
  echo "构建失败：找不到可执行文件 $BIN" >&2
  exit 1
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$BIN_NAME"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"

# 可选图标与 Logo 图形（悬浮按钮复用同一图形）
if [ -f "$ROOT/Resources/AppIcon.icns" ]; then
  cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
  /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$APP/Contents/Info.plist" >/dev/null
fi
if [ -f "$ROOT/Resources/LogoMark.png" ]; then
  cp "$ROOT/Resources/LogoMark.png" "$APP/Contents/Resources/LogoMark.png"
fi

# 刷新 Launch Services 对 Services 的注册
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
"$LSREGISTER" -f "$APP" >/dev/null 2>&1 || true

# 签名：优先用本机 Apple Development 证书。
# TCC 辅助功能授权按「证书 + Bundle ID」记忆，重建二进制不会失效；
# ad-hoc 签名按 cdhash 记忆，每次重建都要重新授权。
# 可用 SIGN_IDENTITY="..." 指定其它签名身份；找不到证书时回退 ad-hoc。
IDENTITY="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Apple Development/ {print $2; exit}')}"
if [ -n "$IDENTITY" ] && codesign --force --deep --sign "$IDENTITY" "$APP" >/dev/null 2>&1; then
  echo "签名：$IDENTITY"
else
  codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || echo "警告：codesign 失败" >&2
  echo "签名：ad-hoc（重建后可能需要在系统设置里重新开关辅助功能授权）" >&2
fi

echo "已生成：$APP"
echo "运行：open \"$APP\""
