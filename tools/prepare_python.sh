#!/bin/bash
# 在云端 Mac 上准备 iPhone 版要装进去的 Python 部分（在仓库根目录运行）
#   ios/Python.xcframework  BeeWare 编好的 iPhone 版 Python 3.13
#   ios/pyapp/              电脑版 app/ 解析核心 + 安卓版 android_bridge.py + ios_bridge.py
#   ios/app_packages/       yt-dlp 等纯 Python 依赖
set -euo pipefail
PY_TAG=${PY_TAG:-3.13-b18}
# 上游源码（魔师帝 / link-downloader，GPL-3.0）：锁定版本，升级时改这里
LD_REPO=https://github.com/MoyerZhang-Claude/link-downloader.git
LD_COMMIT=${LD_COMMIT:-36e69c9df442105593203ff67488df61685a97a8}
YTDLP=2026.11.23
YTDLP_EJS=0.8.0

cd ios
rm -rf Python.xcframework pyapp app_packages _py _ld

echo "== 下载 iPhone 版 Python $PY_TAG"
mkdir _py
gh release download "$PY_TAG" -R beeware/Python-Apple-support -p "Python-3.13-iOS-support.*.tar.gz" -D _py
tar -xzf _py/*.tar.gz -C _py
mv _py/Python.xcframework .
ls Python.xcframework
ls Python.xcframework/ios-arm64 | head
ls Python.xcframework/build Python.xcframework/lib Python.xcframework/ios-arm64/lib-arm64 2>&1 | head -20

echo "== 拿解析核心源码 $LD_COMMIT"
git init -q _ld
git -C _ld fetch -q --depth 1 "$LD_REPO" "$LD_COMMIT"
git -C _ld checkout -q FETCH_HEAD
mkdir -p pyapp/app
for f in __init__.py core.py extractors.py collection.py bilibili.py danmaku.py config.py history.py fastdl.py fastfd.py \
         bili_lists.py core_update.py app_update.py gdrive.py cloud_guide.py secure_store.py runtime_update.py \
         page_sniff.py sniffer.py browser.py comments.py comment_page.py; do
  cp "_ld/app/$f" pyapp/app/
done
printf "# 构建时生成，不要手改\nYTDLP = '%s'\nYTDLP_EJS = '%s'\n" "$YTDLP" "$YTDLP_EJS" > pyapp/app/_bundled.py
cp _ld/android/app/src/main/python/android_bridge.py pyapp/
cp _ld/LICENSE pyapp/LICENSE-link-downloader.txt
cp python/ios_bridge.py pyapp/

echo "== 装纯 Python 依赖"
python3 -m pip install -q --break-system-packages --target app_packages --only-binary=:all: --platform any --python-version 3.13 \
  --implementation py "yt-dlp==$YTDLP" "yt-dlp-ejs==$YTDLP_EJS" requests segno certifi
ls app_packages
rm -rf _py _ld
