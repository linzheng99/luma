#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

name="Luma"
bundle="app.luma.local"
configuration=release
build="$PWD/.build"
out="$PWD/dist"
extra=()
case "${1:-}" in
  --verify-ui)
    name="Luma QA"
    bundle="app.luma.local.verify"
    configuration=debug
    build="${LUMA_VERIFY_BUILD:-$build}"
    out="$build/Verification"
    extra+=(--scratch-path "$build")
    extra+=(-Xswiftc -DLUMA_VERIFY)
    ;;
  "") ;;
  *) echo "Usage: Scripts/package.sh [--verify-ui]" >&2; exit 2 ;;
esac
mkdir -p "$out" "$build"/{clang-cache,swift-cache,package-cache,config,security}
export CLANG_MODULE_CACHE_PATH="$build/clang-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$build/swift-cache"
options=(--manifest-cache local -c "$configuration" --cache-path "$build/package-cache" --config-path "$build/config" --security-path "$build/security")
if [[ "${LUMA_LOCAL_SANDBOX:-0}" == 1 ]]; then options+=(--disable-sandbox); fi
if [[ "$configuration" == debug ]]; then options+=("${extra[@]}"); fi
swift build "${options[@]}" --product Luma
bin=$(swift build "${options[@]}" --show-bin-path)
temp=$(mktemp -d "$build/Package.XXXXXXXX")
trap 'rm -rf "$temp"' EXIT
app="$temp/$name.app"
contents="$app/Contents"
resources="$contents/Resources"
mkdir -p "$contents/MacOS" "$resources"
cp "$bin/Luma" "$contents/MacOS/Luma"
if [[ "$configuration" == release ]]; then
  /usr/bin/strip -x "$contents/MacOS/Luma"
fi
# Keep the full artwork for the Dock icon below.
/usr/bin/sips --resampleHeightWidthMax 256 Resources/Ermine.png --out "$resources/Ermine.png" >/dev/null
cp Resources/Sora-*.ttf Resources/Sora-OFL.txt "$resources/"
icon="$build/Ermine.icns"
if [[ ! -s "$icon" || Resources/Ermine.png -nt "$icon" || Scripts/Icon.swift -nt "$icon" ]]; then
  swift -module-cache-path "$CLANG_MODULE_CACHE_PATH" Scripts/Icon.swift Resources/Ermine.png "$temp/Ermine.iconset"
  /usr/bin/iconutil -c icns "$temp/Ermine.iconset" -o "$icon"
fi
cp "$icon" "$resources/"
types=""
if [[ "$configuration" == release ]]; then
  types=$(cat <<'TYPES'
  <key>NSDownloadsFolderUsageDescription</key><string>在你打开图片后，读取下载目录中的相邻图片，以便用方向键浏览。</string>
  <key>NSDesktopFolderUsageDescription</key><string>在你打开图片后，读取桌面上的相邻图片。</string>
  <key>NSDocumentsFolderUsageDescription</key><string>在你打开图片后，读取当前文件夹中的相邻图片。</string>
  <key>CFBundleDocumentTypes</key><array>
    <dict>
      <key>CFBundleTypeName</key><string>图片</string>
      <key>CFBundleTypeRole</key><string>Viewer</string>
      <key>LSHandlerRank</key><string>Alternate</string>
      <key>LSItemContentTypes</key><array>
        <string>public.jpeg</string><string>public.png</string><string>public.tiff</string>
        <string>org.webmproject.webp</string><string>public.heic</string><string>public.heif</string>
        <string>public.avif</string><string>com.compuserve.gif</string><string>com.microsoft.bmp</string>
        <string>public.jpeg-2000</string><string>com.microsoft.ico</string><string>com.apple.icns</string>
      </array>
    </dict>
  </array>
TYPES
)
fi
cat > "$contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  $types
  <key>CFBundleIdentifier</key><string>$bundle</string>
  <key>CFBundleName</key><string>$name</string>
  <key>CFBundleDisplayName</key><string>$name</string>
  <key>CFBundleExecutable</key><string>Luma</string>
  <key>CFBundleIconFile</key><string>Ermine.icns</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleDevelopmentRegion</key><string>zh_CN</string>
  <key>CFBundleLocalizations</key><array><string>zh-Hans</string></array>
  <key>CFBundleShortVersionString</key><string>1.0.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.photography</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSSupportsAutomaticGraphicsSwitching</key><true/>
</dict>
</plist>
PLIST
/usr/bin/plutil -lint "$contents/Info.plist"
/usr/bin/codesign --force --sign - --timestamp=none "$app"
/usr/bin/codesign --verify --deep --strict "$app"
dest="$out/$name.app"
if [[ -e "$dest" ]]; then
  [[ -d "$dest" && ! -L "$dest" && "$(/usr/bin/plutil -extract CFBundleIdentifier raw "$dest/Contents/Info.plist")" == "$bundle" ]] || {
    echo "Existing output is not a matching Luma bundle: $dest" >&2; exit 1
  }
  mv "$dest" "$temp/previous.app"
fi
if ! mv "$app" "$dest"; then
  if [[ -d "$temp/previous.app" ]]; then mv "$temp/previous.app" "$dest"; fi
  exit 1
fi
printf 'Built %s\n' "$dest"

