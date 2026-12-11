#!/bin/bash
# Xcode 编译的最后一步：把 Python 标准库、解析核心、第三方包装进 App，
# 并把标准库里的 .so 扩展模块包成 framework（iOS 只允许从 Frameworks 里加载二进制）。
# 照着 CPython 官方 iOS 说明里的 install_python / install_dylib 写的。
set -e
XCF="$PROJECT_DIR/Python.xcframework"
APP="$CODESIGNING_FOLDER_PATH"
case "$PLATFORM_NAME" in
  iphonesimulator) SLICE=$(ls -d "$XCF"/ios-*simulator | head -1) ;;
  *) SLICE="$XCF/ios-arm64" ;;
esac
echo "Python 切片：$SLICE"; ls "$XCF/build" || true
# 官方做法：xcframework 自带 build/utils.sh（3.13 的 BeeWare 包也有）
if [ -f "$XCF/build/utils.sh" ]; then
  echo "用官方 utils.sh 安装"
  source "$XCF/build/utils.sh"
  install_python Python.xcframework pyapp app_packages
  echo "装好了：$(find "$APP/Frameworks" -maxdepth 1 -name '*.framework' | wc -l) 个 framework，Python 目录 $(du -sh "$APP/python" | cut -f1)"
  exit 0
fi
# 3.13 的布局：纯 Python 标准库在 xcframework/lib/python3.x，二进制模块在 切片/lib-<架构>/python3.x/lib-dynload
STD="$XCF/lib"; [ -d "$SLICE/lib/python3.13" ] && STD="$SLICE/lib"
PYVER=$(ls "$STD" | grep -E '^python3\.[0-9]+$' | head -1)
echo "Python 版本目录：$STD/$PYVER"

mkdir -p "$APP/python/lib"
rsync -a --delete \
  --exclude '__pycache__' --exclude 'test/' --exclude 'tests/' --exclude 'idlelib/' --exclude 'tkinter/' \
  --exclude 'turtledemo/' --exclude 'ensurepip/' --exclude 'lib2to3/' --exclude 'pydoc_data/' --exclude 'config-*' \
  "$STD/$PYVER" "$APP/python/lib/"
# 二进制模块：模拟器有两个架构，用 lipo 合成一个
DYN="$APP/python/lib/$PYVER/lib-dynload"; mkdir -p "$DYN"
ARCHDIRS=$(ls -d "$SLICE"/lib-*/"$PYVER"/lib-dynload 2>/dev/null || true)
FIRST=$(echo "$ARCHDIRS" | head -1)
if [ -n "$FIRST" ]; then
  for so in "$FIRST"/*.so; do
    n=$(basename "$so"); parts=""
    for d in $ARCHDIRS; do [ -f "$d/$n" ] && parts="$parts $d/$n"; done
    if [ $(echo $parts | wc -w) -gt 1 ]; then lipo -create $parts -output "$DYN/$n"; else cp "$so" "$DYN/$n"; fi
  done
fi
echo "lib-dynload：$(ls "$DYN" | wc -l) 个"
rsync -a --delete --exclude '__pycache__' "$PROJECT_DIR/pyapp/" "$APP/pyapp/"
rsync -a --delete --exclude '__pycache__' --exclude '*.dist-info' --exclude 'bin/' "$PROJECT_DIR/app_packages/" "$APP/app_packages/"

# .so → Frameworks/<模块名>.framework/<模块名>，原位置留一个 .fwork 文件指过去
mkdir -p "$APP/Frameworks"
find "$APP/python/lib/$PYVER/lib-dynload" "$APP/app_packages" -name "*.so" | while read -r FULL; do
  REL=${FULL#"$APP/"}
  case "$REL" in
    python/lib/*/lib-dynload/*) MOD=${REL#python/lib/$PYVER/lib-dynload/} ;;
    app_packages/*) MOD=${REL#app_packages/} ;;
  esac
  NAME=$(echo "$MOD" | cut -d . -f 1 | tr / .)
  BID=$(echo "$PRODUCT_BUNDLE_IDENTIFIER.$NAME" | tr _ -)
  FW="Frameworks/$NAME.framework"
  mkdir -p "$APP/$FW"
  cat > "$APP/$FW/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleExecutable</key><string>$NAME</string>
<key>CFBundleIdentifier</key><string>$BID</string>
<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleSupportedPlatforms</key><array><string>iPhoneOS</string></array>
<key>CFBundleVersion</key><string>1</string>
<key>MinimumOSVersion</key><string>13.0</string>
</dict></plist>
PLIST
  echo "$FW/$NAME" > "${FULL%.so}.fwork"
  echo "${REL%.so}.fwork" > "$APP/$FW/$NAME.origin"
  mv "$FULL" "$APP/$FW/$NAME"
  if [ -n "$EXPANDED_CODE_SIGN_IDENTITY" ]; then
    codesign --force --sign "$EXPANDED_CODE_SIGN_IDENTITY" ${OTHER_CODE_SIGN_FLAGS:-} -o runtime --timestamp=none --preserve-metadata=identifier,entitlements,flags --generate-entitlement-der "$APP/$FW"
  fi
done
echo "装好了：$(find "$APP/Frameworks" -maxdepth 1 -name '*.framework' | wc -l) 个 framework，Python 目录 $(du -sh "$APP/python" | cut -f1)"
