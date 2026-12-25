# adaptive_liquid_glass 接入取舍（2026-12-25）

用户要求参考 pub.dev/packages/adaptive_liquid_glass 实现与 iOS
相同效果。评估后**小步接入**：保留自研 `GlassSurface` API 与三档
设置，iOS 上内部委托该包，Android 保留自研渲染。

## 评估结论

| 项 | 结论 |
|---|---|
| 许可 | MIT（含 liquid_glass_widgets 适配代码，MIT），可商用 |
| 版本 | 0.11.1（2026-10 首发，12-24 更新，活跃维护）；0.x 有 API 变动风险，锁 `^0.11.0` 并以自研 API 隔离，升级只改 `glass_surface.dart` 一处 |
| 效果 | iOS 26+ 用 SwiftUI `GlassEffectContainer` 原生绘制（作者测 75 场景 SSIM ≥0.9996）；iOS 15–25 fragment shader 拟合（SSIM ≥0.95）。这是自研版做不到的真折射 |
| 工具链 | 要求 Flutter ≥3.47 / Dart ≥3.13，本机 3.50.4 / 3.14.4 满足 |
| 依赖冲突 | 需 `material_ui` + `cupertino_ui`；`cupertino_ui` 要求 intl ^0.20.2，本项目 intl 0.18.1 → 升 0.20.3，无 API 破坏（analyze/test 全过） |
| 迁移成本 | 全量迁 material_ui 导入会触碰全仓；改用官方桥接 `MaterialApp(builder: GlassMaterialBridge.builder)`，零页面改动。代价：analyze 多出 material/cupertino 弃用 info 提示（存量级，非 error/warning） |
| 包体积 | 包本体约 11MB（含示例/截图资产，源码+shader 实际入包远小于此）；APK 增量待云构建实测记录 |
| iOS 部署目标 | 包 podspec/SPM 要求 iOS 15.0 → 工程 13.0 升 15.0。影响：iOS 13/14 设备（iPhone 6s/7 时代且未升级）不能安装；TestFlight 流程不变（workflow 无版本硬编码，docs/testflight.md 已同步） |

## 接入范围与 mode 映射

只换导航/浮层玻璃的渲染后端，调用点零改动（底栏、顶栏、玻璃
按钮、地图控件、弹窗、底部 sheet、设置预览全部经 `GlassSurface`）。

| 设置档 | iOS 渲染 | Android/Web 渲染 |
|---|---|---|
| 液态玻璃 liquid | 包 `Glass.regular` + `GlassRenderMode.auto`（26+ 原生，15–25 shader） | 自研 BackdropFilter 玻璃 |
| 毛玻璃 frosted | 包 `Glass.regular` + `GlassRenderMode.shader`（强制 Flutter 绘制，与液态档可区分） | 自研磨砂 |
| 不透明 opaque | 自研纯色（零外影） | 自研纯色（零外影） |

- `main()` 调 `AdaptiveLiquidGlass.initialize()` 预加载 shader。
- `app.dart` builder 套 `LiquidGlassTheme(batchImplicitGroups: true)`
  （iOS 26 多组玻璃共享 platform view，防创建卡顿）+
  `GlassMaterialBridge`（桥主题/本地化给包的 Material 降级路径）。
- 自研参数 density/backdrop/emphasis 在 iOS 委托路径下忽略：
  原生玻璃按底图自适应，浓度不再需要手动调。
- 阴影规范（shadows.md）不破：委托路径不叠加任何 boxShadow，
  包的玻璃只有系统级边缘光；源码审计测试继续拦截内联阴影。
  opaque 档不进包，正是因为包的 Material 降级带 elevation 1
  投影，与零外影规范冲突。

## Android 取舍

**不开启 `supportLiquidGlassOnAndroid`**，Android 继续自研玻璃：

- 包在 Android 默认降级 Material 3 表面：观感从玻璃回退成
  实心卡 + elevation 投影，比现状差且破阴影规范。
- 可选 shader 玻璃在 Impeller 下每层约 110–200MB GPU 内存
  （包文档实测，1080×2340）；虽有共享层与
  `androidShaderBudget`，低端机仍有 OOM/掉帧风险，且本机无
  安卓真机可验。
- 自研玻璃在 Android 已是用户认可的观感，零额外内存。
- 开关位置：`lib/app.dart` 的 `LiquidGlassThemeData`
  （`supportLiquidGlassOnAndroid: true`）+ `main()` 的
  `initialize(supportLiquidGlassOnAndroid: true)`，将来有高端机
  实测数据再评估，可配合 `androidShaderBudget: 2` 封顶。

## 未验证项

- iOS 26 原生玻璃真机效果（无 Mac/未上 TestFlight，截图环境
  只能跑 iOS 18 shader 路径且 shader 在 flutter test 不加载，
  截图为降级模糊，不代表真机折射）。
- iOS 15–25 shader 真机帧率与发热。
- APK 体积增量（待下次云构建）。
- 包 0.x 后续版本 API 变动（隔离层已备，升级需回归截图）。
