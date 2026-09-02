#!/bin/zsh
# 夸克网盘屏蔽器 - v1.0-beta 构建（Universal 双架构 + DMG + 安装）
set -e
cd "$(dirname "$0")"

VER="1.0-beta"
MIN_MAC="12.0"
APP_NAME="夸克网盘屏蔽器"
APP_EXEC="夸克网盘屏蔽器"
APP="${APP_NAME}.app"
DMG_NAME="12-QuarkCloudDriveBlocker-${VER}-universal.dmg"

# 关键词验证
declare -a KW=(
  "夸克网盘屏蔽器"
  "pending/ 目录不可写"
  "请稍后重试"
  "启用屏蔽"
  "禁用屏蔽"
  "清理待更新文件"
  "打开缓存目录"
)

echo "=========================================="
echo "  夸克网盘屏蔽器 v${VER} 构建"
echo "=========================================="

# ====== ARM64 ======
echo "--- 编译 ARM64 ---"
rm -rf "${APP}_arm"
mkdir -p "${APP}_arm/Contents/MacOS" "${APP}_arm/Contents/Resources"
cat > "${APP}_arm/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key><string>${APP_NAME}</string>
    <key>CFBundleExecutable</key><string>${APP_EXEC}</string>
    <key>CFBundleIconFile</key><string>AppIcon.icns</string>
    <key>CFBundleIdentifier</key><string>com.banqiu.quarkclouddriveblocker</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${VER}</string>
    <key>CFBundleVersion</key><string>${VER}</string>
    <key>LSMinimumSystemVersion</key><string>${MIN_MAC}</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST
if [ -f AppIcon.icns ]; then cp -f AppIcon.icns "${APP}_arm/Contents/Resources/"; fi

swiftc -O -parse-as-library \
  -framework SwiftUI -framework AppKit -framework Cocoa -framework Combine \
  main.swift -o "${APP}_arm/Contents/MacOS/${APP_EXEC}"

echo "✅ ARM64 编译 OK"

# ====== X86_64 ======
echo "--- 编译 X86_64 ---"
rm -rf "${APP}_x64"
mkdir -p "${APP}_x64/Contents/MacOS" "${APP}_x64/Contents/Resources"
cp "${APP}_arm/Contents/Info.plist" "${APP}_x64/Contents/Info.plist"
if [ -f AppIcon.icns ]; then cp -f AppIcon.icns "${APP}_x64/Contents/Resources/"; fi

swiftc -O -parse-as-library \
  -target x86_64-apple-macosx${MIN_MAC} \
  -Xlinker -rpath -Xlinker "@executable_path/../Frameworks" \
  -framework SwiftUI -framework AppKit -framework Cocoa -framework Combine \
  main.swift -o "${APP}_x64/Contents/MacOS/${APP_EXEC}"

echo "✅ X86_64 编译 OK"

# ====== 合并 Universal ======
echo "--- 合并 Universal 二进制 ---"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "${APP}_arm/Contents/Info.plist" "$APP/Contents/Info.plist"
if [ -f AppIcon.icns ]; then cp -f AppIcon.icns "$APP/Contents/Resources/"; fi
lipo -create "${APP}_arm/Contents/MacOS/${APP_EXEC}" "${APP}_x64/Contents/MacOS/${APP_EXEC}" \
  -o "$APP/Contents/MacOS/${APP_EXEC}"
echo "✅ Universal 合并 OK"

# ====== 签名 ======
echo "--- 签名 ---"
codesign --force --deep --sign - "$APP"
echo "✅ 签名完成"

# ====== 验证 ======
echo "--- 验证 ---"
codesign -dvv "$APP" 2>&1 | grep -E "Identifier|Format|Satisfies" | head -5
file "$APP/Contents/MacOS/${APP_EXEC}"
echo "--- 关键词检查 ---"
BIN="$APP/Contents/MacOS/${APP_EXEC}"
for k in "${KW[@]}"; do
  cnt=$(grep -c "$k" "$BIN" 2>/dev/null || echo 0)
  echo "  [$k] × $cnt"
done
echo "图标：$(ls -la "$APP/Contents/Resources/AppIcon.icns" 2>/dev/null | awk '{print $5" bytes"}' || echo MISSING)"

# ====== 打包 DMG ======
echo "--- 打包 DMG ---"
rm -f "$DMG_NAME"
hdiutil create -volname "${APP_NAME}" -srcfolder "$APP" -ov -format UDZO "$DMG_NAME" >/dev/null
DMG_SIZE=$(du -h "$DMG_NAME" | cut -f1)
echo "✅ DMG 已生成：$DMG_NAME ($DMG_SIZE)"

# ====== 装本机 ======
echo "--- 安装到 /Applications ---"
if [ -d "/Applications/$APP" ]; then
  mv -f "/Applications/$APP" "$HOME/.Trash/${APP}-$(date +%Y%m%d-%H%M%S)" 2>/dev/null || true
fi
cp -R "$APP" "/Applications/$APP"
xattr -dr com.apple.quarantine "/Applications/$APP" 2>/dev/null || true
echo "✅ 已安装：/Applications/$APP"

# ====== 冒烟测试 ======
echo "--- 冒烟测试 ---"
"/Applications/$APP/Contents/MacOS/${APP_EXEC}" >/dev/null 2>&1 &
APP_PID=$!
sleep 2
if kill -0 $APP_PID 2>/dev/null; then
  echo "✅ 冒烟启动 OK（PID=$APP_PID）"
  kill $APP_PID 2>/dev/null || true
  wait $APP_PID 2>/dev/null || true
else
  echo "⚠️ 冒烟启动失败"
fi

# ====== 清理临时文件 ======
rm -rf "${APP}_arm" "${APP}_x64"

echo ""
echo "=========================================="
echo "  ✅ 夸克网盘屏蔽器 v${VER} 构建完成！"
echo "  DMG: ${DMG_NAME}"
echo "  已装: /Applications/${APP}"
echo "=========================================="
