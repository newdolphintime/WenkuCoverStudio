# 墨页封面 · WenkuCoverStudio

[![License: MITNC-1.0](https://img.shields.io/badge/License-MITNC--1.0-red.svg)](LICENSE)

基于 Flutter 打造的 Android 出版级书籍封面设计工坊。融合 `moye-studio` 的全套封面排版引擎与 `Wenku8_Flutter` 的纯白 / OLED 纯黑液态玻璃视觉语言，支持实时 3D 精装预览、本机字体导入、手势构图与 4K 高清相册导出。

- **应用名称**：墨页封面
- **Android 包名**：`org.mewx.wenku8_flutter.cover_studio`（可与 `文库` 并存安装）
- **最低系统**：Android 7.0 (API 24)

## 核心功能

- **10 款出版级版式模板**：墨韵竖排、瑞士企鹅、画廊视窗、电影满幅、现代二分、诗意拱门、腰封典藏、极简巨字、文艺刊物、古典画框
- **12 组大师色板 + 自定义调色**：纯色 / 线性渐变 / 径向光晕，6 组独立 HEX & HSV 调色器，5 种程序化纸张/装帧纹理（宣纸、细布、胶片颗粒、建筑细格、点阵画布）
- **8 种常用图书比例 × 3 档清晰度**：内置 `30:41 文库精装`、`2:3 标准 EPUB`、`5:8 Kindle`、`3:4`、`7:10`、`9:16`、`1:1`、`4:3`，支持标准 / 2K / 4K 像素级导出
- **中英文竖横排与本机字体导入**：竖排标点自动旋转与微移，4 种文字工艺特效（纯印 / 柔和浮影 / 精致描边 / 烫金质感），内置思源雅宋、典藏粗宋与文库黑体，支持直接导入手机本地 `.ttf / .otf` 字体
- **图片光影与手势构图**：7 种画框裁切、5 种电影滤镜、柔焦虚化、6 种压字渐变遮罩；直接在预览画布上单指拖拽构图、双指缩放配图
- **东方装帧与方案复用**：朱文 / 白文 / 圆形印章（1～4 字）、6 种装帧外框、6 种无图几何装饰、实体 / 硫酸纸腰封（Obi）、随机灵感生成、本地封面方案收藏与一键套用
- **原生导出与分享**：通过 Android MediaStore 无损导出 PNG / 高清 JPG 至系统相册 `Pictures/墨页封面/`，并支持系统分享直传文库或其他应用

## 本地开发与构建

```bash
flutter pub get
flutter analyze lib
flutter build apk --release --target-platform android-arm,android-arm64,android-x64
```

### Android Release 签名配置

本地签名凭证不会被提交到 Git 仓库（已在 `.gitignore` 中排除）。如需在本地打正式签名包，请在 `android/key.properties` 中配置：

```properties
storePassword=YOUR_STORE_PASSWORD
keyPassword=YOUR_KEY_PASSWORD
keyAlias=cover_studio_release
storeFile=cover-studio-release.p12
```

### GitHub Actions 自动签名发布

本仓库内置 `.github/workflows/release-apk.yml`，在推送 `v*` 标签或手动触发 `workflow_dispatch` 时会自动使用以下 Repository Secrets 完成构建、签名校验并发布 GitHub Release：

- `ANDROID_KEYSTORE_BASE64`（`.p12` 证书的 Base64 编码）
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`
- `ANDROID_STORE_PASSWORD`

## 开源协议 / License

本项目采用 [MIT + NO CLAUDE License (MITNC-1.0)](LICENSE)（`LicenseRef-MITNC-1.0`）发布。除协议第 2 条排除对象外，允许任何人自由使用、修改、分发与商用。
