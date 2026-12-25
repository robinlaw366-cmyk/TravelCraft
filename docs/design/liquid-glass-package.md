# adaptive_liquid_glass 接入取舍（2026-12-25）

用户要求参考 pub.dev/packages/adaptive_liquid_glass 实现与 iOS
相同效果。首轮小步接入（iOS 委托包、Android 自研、不透明自研）后，
用户 2026-12-25 明确要求「只保留原生的，毛玻璃应该也有啊，
不透明应该也在那个包里吧」——核实包 API 后**三档全量切换到包内
实现，自研玻璃（GlassSpec/BackdropFilter/边缘绘制）已删除**，
只保留 `GlassSurface` 接口隔离层与布局型组件。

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

## 包内三档核实（2026-12-25，本地 pub cache 0.11.1 源码）

| 能力 | 包内依据 |
|---|---|
| 材质变体 | `Glass.regular`（标准）、`Glass.clear`（高透明，媒体底）、`Glass.identity`（无效果，子件直出）；预设 `Glass.frosted` = regular 别名、`Glass.crystal` = clear 别名、`Glass.smoke/accent/tinted` |
| 毛玻璃 | 无独立毛玻璃变体/blur 参数；`Glass.frosted` 即 regular。更奶白的磨砂感靠 `.tint(色)`：shader 以 tintStrength × tint alpha 计强度，SwiftUI tint 同理 |
| 不透明 | 无名为 opaque 的材质。两条包内路径：① 全局 `AdaptiveLiquidGlass.reduceTransparency = true` 强制所有玻璃（含原生）变不透明表面——包文档明示可作 app 内设置，但全局开关无法逐件预览三档；② `GlassRenderMode.material` 实色表面 |
| mode | `auto`（iOS 26+ 原生 / 旧 iOS shader / 其他 Material）、`shader`、`native`、`material` |
| Material 路径阴影 | `material_glass.dart` 硬编码：regular 变体 elevation 1、clear 变体 elevation 0，**无配置项**；表面色 = `materialSurface` ?? tint ?? 色板 container（clear 为 surfaceContainerLow 85%） |
| Android shader | `supportLiquidGlassOnAndroid` 开启后 auto 走 shader；`androidShaderBudget` 封顶同时绘制组数，超限降级磨砂模糊 |

## 三档映射（全进包，无自研回退）

调用点零改动（底栏、顶栏、玻璃按钮、地图控件、弹窗、底部 sheet、
设置预览全部经 `GlassSurface` 接口隔离层）。

| 设置档 | iOS | Android/Web |
|---|---|---|
| 液态 liquid | `Glass.regular` + auto（26+ 原生，15–25 shader） | `Glass.clear` + auto → 包 Material 表面，elevation 0 |
| 毛玻璃 frosted | `Glass.frosted` + 表面色 tint（alpha .55）+ auto | `Glass.clear` + 同 tint + auto → Material 表面，elevation 0 |
| 不透明 opaque | `Glass.clear.materialSurface(tokens.card)` + material（实色、elevation 0） | 同左 |

- 非 iOS 用 clear 而非 regular：包 Material 路径 regular 硬编码
  elevation 1 投影且关不掉，与阴影规范（shadows.md 零外影）冲突；
  clear 是包内同一路径的零投影变体。iOS 原生/shader 玻璃自带
  系统级边缘光与极轻环境影，与 SwiftUI 一致，非彩色投影。
- 毛玻璃不强制 shader mode：否则 Android 会走 shader 玻璃
  （每层约 110–200MB GPU 内存），且毛玻璃比液态档更「玻璃」
  不合档位语义；tint 增奶白感已可区分。
- 不透明不用 reduceTransparency 全局开关：设置页要同屏预览三档，
  全局开关做不到；material 实色路径逐件可控、颜色用自有令牌
  保对比度。
- `main()` 调 `AdaptiveLiquidGlass.initialize()` 预加载 shader；
  `app.dart` 套 `LiquidGlassTheme(batchImplicitGroups: true)` +
  `GlassMaterialBridge`。源码审计测试拦截 BackdropFilter/GlassSpec
  回潮（test/widgets/adaptive_glass_test.dart）。

## Android 取舍

**按包默认行为走，不开启 `supportLiquidGlassOnAndroid`**：auto 在
Android 落到包的 Material 3 表面（clear 变体，elevation 0）。
可选 shader 玻璃在 Impeller 下每层约 110–200MB GPU 内存（包文档
实测），低端机 OOM/掉帧风险高且无真机可验；如将来开启，须同时
设 `androidShaderBudget: 2` 封顶并在 `main()` 传
`initialize(supportLiquidGlassOnAndroid: true)`，开关位置
`lib/app.dart` 的 `LiquidGlassThemeData`。

## 未验证项

- iOS 26 原生玻璃真机效果（无 Mac/未上 TestFlight，截图环境
  只能跑 iOS 18 shader 路径且 shader 在 flutter test 不加载，
  截图为降级模糊，不代表真机折射）。
- iOS 15–25 shader 真机帧率与发热。
- APK 体积增量（待下次云构建）。
- 包 0.x 后续版本 API 变动（隔离层已备，升级需回归截图）。
