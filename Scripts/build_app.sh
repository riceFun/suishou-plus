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

# 可选图标
if [ -f "$ROOT/Resources/AppIcon.icns" ]; then
  cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
  /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$APP/Contents/Info.plist" >/dev/null
fi

# 刷新 Launch Services 对 Services 的注册
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
"$LSREGISTER" -f "$APP" >/dev/null 2>&1 || true

codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || echo "警告：codesign 失败，应用仍可尝试直接运行" >&2

echo "已生成：$APP"
echo "运行：open \"$APP\""
