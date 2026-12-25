# 液态玻璃质感增强设计（Superpowers 方法论）

日期：2026-12-25。目标：更贴近 iOS Liquid Glass 的透明质感。先不商业化；
不引入第三方玻璃包；三档（液态/毛玻璃/不透明）与现有 `GlassSurface` API
向后兼容，新增参数全部可选。

## 现状与差距

现有 `GlassSurface`：BackdropFilter blur 16（液态）/12（毛玻璃）、饱和度
170% 矩阵、1px 高光描边 + 1.2px 顶部内高光线、固定 tint alpha
（浅 .52 / 深 .55）。与 iOS Liquid Glass 的差距：

1. 边缘没有「折射亮线」——iOS 玻璃边缘有方向性高光（顶/左亮、底带环境
   反射色）与内阴影带来的厚度感，现只有均匀描边。
2. 顶部高光是 1px 线，iOS 是柔和的镜面高光带（specular band）。
3. tint 固定 alpha：压在亮照片上深色模式文字对比度不足（实测深色
   alpha .55 压纯白底，ink 对比度约 3.2:1），压在暗底上浅色模式也
   临界（alpha .52 压纯黑约 4.4:1）。iOS 会按背景明暗自适应。
4. 圆角是普通圆弧，iOS 是 squircle（连续曲率）。
5. 无形变/弹性动效：底栏选中态是静态色块，按钮无按压反馈，顶栏不随
   滚动变浓。

## 方案

### 1. 材质参数层 `GlassSpec`（纯逻辑，可单测）

把材质决策从 widget 里抽成纯函数
`GlassSpec.resolve(mode, tokens, backdrop, density, backdropLuminance, emphasis)`，
返回 blur、顶/底 tint 色、饱和度、亮度提升、边缘高光强度、镜面带强度、
内阴影强度。widget 只负责按 spec 绘制。好处：对比度/单调性/档位差异
全部可写纯单测，不依赖 golden。

- **动态 tint**：新增 `GlassBackdrop { plain, map, photo }` 预设。
  底图越繁忙/越亮，alpha 越高保对比度；纯色底最通透。
  浅色顶 alpha：plain .52 / map .60 / photo .66；
  深色顶 alpha：plain .56 / map .64 / photo .74；底 alpha = 顶 × 0.90
  （渐变透气感）。可选 `backdropLuminance`（0–1）在此基础上连续微调：
  浅色模式暗底加浓（护 ink）、深色模式亮底加浓。
- **density（0–1）**：滚动浓度，alpha 额外 +0.28×density（封顶 .94），
  顶栏滚动后变浓。纯函数 `glassDensityForOffset(offset)` 映射滚动量。
- **颜色矩阵**：液态饱和度 170%→180%，并加亮度提升（浅 +0.045 /
  深 +0.02，矩阵平移项），模拟玻璃提亮背景；毛玻璃饱和度 125% +
  alpha ×1.28。矩阵由 `glassColorMatrix(saturation, brightness)` 生成，
  可单测系数。
- **对比度守则**：ink 对「tint 合成到代表性底图」≥ 4.5:1，
  plain 对应用底色、map 对地图层色+主色/珊瑚、photo 对纯黑/纯白/
  亮暗照片色，浅深两套都测。inkSecondary 只保证 plain 与地图层色
  ≥4.5（整块品牌色/极端照片底上次级文字不承诺，导航主文字用 ink/primary）。

### 2. 边缘折射感与镜面带（CustomPaint）

- `_GlassEdgePainter` 沿 squircle 路径描边：线性渐变描边，顶/左为
  高光白（浅 .95 / 深 .55 alpha），右下过渡到环境反射 tint
  （主色青绿的浅色版，模拟底边反射环境色）；线宽 1.2。
- 内阴影：同路径向内偏移描边 + MaskFilter blur，底部最重，营造
  玻璃厚度；顶部内侧再叠一条柔和高光描边。
- 镜面高光带：顶部约 42% 高度（封顶 30px）的柔和渐变带
  （白 alpha .34→0，带一点左上斜向），替代 1.2px 线；按压
  `emphasis` 时增强。
- 不透明档：无模糊、无镜面带、边缘退化为 outline 描边（省电档
  不假装玻璃）。

### 3. Squircle 圆角

用 Flutter 内置 `ContinuousRectangleBorder` 的 outer path 做裁剪
（ClipPath）与边缘描边路径；现有 `borderRadius` 参数不变，内部把
每角半径钳制到短边一半（胶囊/圆形按钮不溢出）。注意
ContinuousRectangleBorder 的视觉曲率比同半径圆弧更「方」，半径
数值沿用现有调用点，观感即 iOS 式连续曲率。

### 4. 真折射 shader 取舍（评估结论：本轮不做）

评估过 fragment shader 边缘位移（`.frag` + `FragmentProgram` +
BackdropFilter 自定义 filter 需要 `ImageFilter.shader`，Flutter
3.50 仍无公开 API 把自定义 shader 用作 backdrop filter——
`FragmentShader` 只能画在内容层，拿不到背景像素；要真折射只能
先把背景渲染成纹理再采样，等于自建合成管线）。

- 风险：Impeller 下 backdrop 采样无公开通道；自建纹理管线在滚动
  列表/地图瓦片上每帧重绘背景，帧率与内存不可控；测试环境
  （Skia 软件渲染）与真机表现不一致，无法在本环境验证降级路径。
- 收益：边缘几像素的位移折射，在导航栏尺寸上与「边缘亮线渐变 +
  内阴影 + 饱和度/亮度矩阵」的感知差距很小。
- 结论：本轮用绘制层模拟折射感（第 2 点），不写 `.frag`，不改
  pubspec shaders。未来路径：等 Flutter 公开 backdrop shader API
  （或 Impeller 的 backdrop filter 扩展）后，在 `GlassSpec` 后面
  加一层可选 shader 边缘位移，失败/不支持时回退当前绘制——
  spec 层已隔离，widget 层可替换。真机帧率仍未验证（见 README）。

### 5. 动效（尊重 disableAnimations）

- 底栏选中胶囊：抽 `GlassNavBar` 组件，胶囊 `AnimatedPositioned`
  弹性滑动（`Curves.elasticOut`，560ms，轻微过冲的液态感），
  胶囊本身带内高光描边；`MediaQuery.disableAnimations` 时时长 0。
- `GlassIconButton` 按压形变：scale .92 + emphasis 高光增强，
  120ms easeOut；禁用动画时无形变、仅高光瞬时切换。
- 顶栏滚动浓度：详情页监听已有 `_scrollController`，
  `glassDensityForOffset` 映射到 GlassSurface.density（变化量
  >0.02 才 setState，避免每像素重建）。
- 中心创建按钮（FAB 角色）：外层玻璃圆环（backdrop map）+
  内层主色渐变圆，保留品牌色与白图标对比度。

### 6. 应用面扩大（守导航/浮层规则）

玻璃只进导航层与浮层层，内容卡仍不透明，单屏 BackdropFilter
受控（≤3 处，弹窗出现时底栏在 scrim 下不计）：

- FAB：中心创建按钮玻璃环（上）。
- 底部弹窗：`showGlassModalBottomSheet` 助手（透明底 + 玻璃面
  density .45 + 拖拽柄），用于主页面创建菜单与创建攻略表单。
- 对话框：`GlassDialog`（density .5），ConfirmDialog 改走它；
  登录过期对话框同步。
- 搜索框：首页搜索框改 GlassSurface（plain）；选点页搜索框已有
  玻璃，补 backdrop: map；选点页顶栏 backdrop: map。
- 筛选 chips 选中态：主题层 chipTheme 选中色改半透明主色容器 +
  高光描边（玻璃观感但不逐 chip 开 BackdropFilter——一排 chip
  逐个模糊违反单屏受控且帧率不可控；chip 若位于玻璃工具栏内
  则天然共享其 backdrop）。
- `BackdropFilter.grouped`：Flutter 3.50 已有（widgets/basic.dart，
  配合 `BackdropGroup` 共享 backdrop 输入）。GlassSurface 统一用
  `.grouped`（无祖先 group 时自动退化为普通 backdrop，源码已确认
  backdropKey 为 null）；主页面与选点页用 `BackdropGroup` 包裹，
  底栏+创建环、顶栏+搜索框共享一次 backdrop 采样。

### 7. 深色调校与设置预览

深色 alpha 上调（见动态 tint）、边缘高光 alpha .55、环境反射用
深青绿；设置页预览换「繁忙背景」（地图色块+路线虚线+彩色圆点+
文字行）衬托透明感，并标注当前档位名。

## 验证

- analyze 0/0；test 全过，新增：GlassSpec 参数/单调性/对比度、
  矩阵系数、density 映射、widget 三档渲染（不透明无
  BackdropFilter）、按压形变与 disableAnimations 降级、胶囊滑动。
- 截图 harness 新增 30–35：新材质底栏（繁忙底）/ 地图繁忙背景
  （顶栏+搜索+浮动按钮）/ 玻璃弹窗与对话框 / 深色 / 设置预览 /
  新旧材质对比。逐张人工检查非白屏、中文正常、透明感可见。
- 真机帧率未验证：本环境无真机，BackdropFilter 在低端安卓的
  帧率需真机确认；三档可降级是兜底。
