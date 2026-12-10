# 下载器 iPhone 版

把开源项目 [link-downloader](https://github.com/MoyerZhang-Claude/link-downloader)（GPL-3.0）的解析核心搬到 iPhone：
界面用 SwiftUI（iOS 26 液态玻璃）重写，解析和下载用内嵌的 Python 3.13 跑同一套 yt-dlp 代码，
音视频用 AVFoundation 直接合并成 MP4。

推到 `xiazaiqi` 分支后，GitHub Actions 会编出没签名的 ipa（Actions → 下载器 iPhone 版 → xiazaiqi），自签后安装。
