# 旅记

一本旅行手账（Flutter 客户端，与微信小程序同设计）。

打开是书架和最近几页，一次旅行一本手账。页是自由拼贴画布：
照片、贴纸、tag、票根、天气邮戳、小地图卡随便拖，文字可多可少，
编排就是内容。素材随手记，事后编入页里。整本或选几页可以
拼成长图分享，分享前可脱敏。

## 结构

- 3 tab：手账本 / 素材 / 我的，无中央加号
- 数据只存在这台设备，不用登录；旧版攻略会自动迁移成手账本，
  旧数据不删除
- 旧版工具（体检、副驾、AA 记账、预算、地图选点、收件箱、
  离线包、足迹统计、登录云同步）已整体删除，只留手账核心
- 液态玻璃三档走 adaptive_liquid_glass 包内实现
  （见 docs/design/liquid-glass-package.md），阴影规范见
  docs/design/shadows.md

## 开发

```bash
flutter pub get
flutter analyze
flutter test
```

截图 harness：`flutter test test/screenshots/app_screenshots_test.dart`
（书架/编辑器/素材/长拼图/我的/三 tab）。

安卓出包与 iOS TestFlight 走 GitHub Actions
（.github/workflows/android-apk.yml、ios-testflight.yml），
签名材料只经 Secrets 注入，不进仓库。
