#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# CC 原生 iOS 打包脚本
#
#   用法一（有证书，直接出可安装的签名 IPA）：
#     TEAM_ID=你的TeamID BUNDLE_ID=cn.yccmhq.cc ./scripts/build-ipa.sh signed
#
#   用法二（没有证书 / 想用 Sideloadly 自己签）：
#     ./scripts/build-ipa.sh unsigned
#     → 产出 build/CCNative-unsigned.ipa，拖进 Sideloadly 用你的证书签
# ---------------------------------------------------------------------------
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

MODE="${1:-unsigned}"
CONFIG="${CONFIG:-Release}"
BUNDLE_ID="${BUNDLE_ID:-cn.yccmhq.cc}"
TEAM_ID="${TEAM_ID:-}"
OUT="$ROOT/build"

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "❌ 没找到 xcodebuild。iOS 应用必须在 macOS + Xcode 上编译（或走 GitHub Actions 的 macOS 机器）。"
  exit 1
fi

rm -rf "$OUT"
mkdir -p "$OUT"

echo "▶ 清理并归档（$CONFIG）…"

if [ "$MODE" = "signed" ]; then
  if [ -z "$TEAM_ID" ]; then
    echo "❌ signed 模式需要 TEAM_ID=xxxxxxxxxx（Apple 开发者 Team ID）"
    exit 1
  fi
  cat > "$OUT/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key>
  <string>development</string>
  <key>signingStyle</key>
  <string>automatic</string>
  <key>teamID</key>
  <string>${TEAM_ID}</string>
  <key>stripSwiftSymbols</key>
  <true/>
  <key>compileBitcode</key>
  <false/>
  <key>provisioningProfiles</key>
  <dict>
    <key>${BUNDLE_ID}</key>
    <string>${PROFILE_NAME:-}</string>
  </dict>
</dict>
</plist>
PLIST

  xcodebuild \
    -project CCNative.xcodeproj \
    -scheme CCNative \
    -configuration "$CONFIG" \
    -sdk iphoneos \
    -destination 'generic/platform=iOS' \
    -archivePath "$OUT/CCNative.xcarchive" \
    -allowProvisioningUpdates \
    DEVELOPMENT_TEAM="$TEAM_ID" \
    PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
    archive

  xcodebuild -exportArchive \
    -archivePath "$OUT/CCNative.xcarchive" \
    -exportPath "$OUT/ipa" \
    -exportOptionsPlist "$OUT/ExportOptions.plist" \
    -allowProvisioningUpdates

  IPA="$(find "$OUT/ipa" -name '*.ipa' | head -1)"
  echo "✅ 签名 IPA：$IPA"
  echo "   用 Apple Configurator / 爱思助手 / Sideloadly 直接安装即可。"
else
  xcodebuild \
    -project CCNative.xcodeproj \
    -scheme CCNative \
    -configuration "$CONFIG" \
    -sdk iphoneos \
    -destination 'generic/platform=iOS' \
    -archivePath "$OUT/CCNative.xcarchive" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGN_IDENTITY="" \
    DEVELOPMENT_TEAM="" \
    PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" \
    archive

  mkdir -p "$OUT/Payload"
  cp -R "$OUT/CCNative.xcarchive/Products/Applications/CCNative.app" "$OUT/Payload/"
  # 未签名包必须先去掉旧的签名残留，否则 Sideloadly 会报错
  rm -rf "$OUT/Payload/CCNative.app/_CodeSignature" "$OUT/Payload/CCNative.app/embedded.mobileprovision" || true
  (cd "$OUT" && zip -qry "CCNative-unsigned.ipa" Payload)

  echo "✅ 未签名 IPA：$OUT/CCNative-unsigned.ipa"
  echo "   下一步：在 Windows 上用 Sideloadly 导入这个 ipa，选你的证书（p12 + mobileprovision）或 Apple ID 自签安装。"
fi
