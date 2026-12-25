# 阴影规范（Shadow Rules）

> 2026-12-25 用户两次反馈按钮下方阴影奇怪后复盘确立。核心结论：
> 本 app 的分层靠材质、描边与高光，不靠投影。阴影只允许作为
> 卡片/浮层的极轻环境光遮蔽存在。

## 规则

1. **按钮零外阴影**：主/次/图标按钮、FAB、Tab 选中胶囊、chips、
   封面缩略图、头像编辑钮等一律无 `boxShadow`，Material
   `elevation` 恒为 0。分层靠 tint 底、高光描边与文字色。
2. **玻璃控件零外阴影**：`GlassSurface` 不叠加任何自有阴影，材质
   全委托 adaptive_liquid_glass。包的原生/shader 玻璃自带系统级
   边缘光与极轻环境影（与 SwiftUI 一致，不可关、非彩色）；包的
   Material 路径 regular 变体硬编码 elevation 1 且无配置项，故
   非 iOS 与不透明档改用包的 clear 变体（elevation 0）守零外影，
   见 docs/design/liquid-glass-package.md。
3. **禁止彩色投影**：阴影颜色必须是中性色（近黑/墨色），禁止
   青绿、珊瑚、封面渐变色等彩色影。透明按钮下方的彩色影会被
   看成一块脏色板，这是本轮问题的直接来源。
4. **分组卡零外阴影**（2026-12-25 iOS 再设计）：内容卡靠与中性
   分组底的底色差分层，`cardShadow` 恒为空。浮层（地图控件/弹窗）
   只允许一层环境影，浅色 alpha ≤ 0.035、深色 alpha ≤ 0.18，
   `offset.dy` ≤ 6、`offset.dx = 0`、`blurRadius` ≥ 16、
   `spreadRadius` ≤ -8，令牌 `AppTokens.raisedShadow`；
   `buttonShadow` 恒为空。
5. **禁止内联阴影**：`BoxShadow(` 只允许出现在阴影令牌文件
   （`lib/theme/app_tokens.dart`、`lib/theme/design_tokens.dart`）
   与时间线选中节点的脉冲光晕（装饰性 glow，非投影）。
   `test/theme/shadow_source_audit_test.dart` 会扫描全 `lib/`
   并拦截内联阴影与非零 elevation。
6. **旧新拟态阴影已废弃**：`neuRaised / neuInward` 等兼容入口
   恒为空，双向硬影（黑影+白影）禁止回潮。
7. **文字阴影例外**：地图标记、封面图上文字为保证可读性可保留
   极轻文字阴影（`TextStyle.shadows`），不属于投影，不受上限制约，
   但不得借此给容器加影。

## 为什么上一轮「收敛」没解决

- 只调了参数（降透明、加大模糊），没质疑「按钮该不该有影」：
  青绿彩色影 alpha 0.13 在浅薄荷底上仍是一块可见色板。
- 令牌收敛了，内联阴影却有 25 处绕过令牌，逐处「清理」时
  又把同一组参数复制粘贴回去，等于没清。
- 玻璃阴影与 `ClipPath` 裁切叠加，偏移影被裁成底边暗带，
  参数再柔和形态也是错的。
- 截图自检看的是缩小总览图，没有放大到按钮局部；对比图选了
  变化最明显的页面，掩盖了残留问题。用户视角的「奇怪」优先于
  自检结论，见 `~/AGENTS.md` 视觉验收规则。

## 验收

- 改动阴影/按钮/玻璃后：跑 `flutter test test/theme/`（含源码审计），
  重截受影响页面并**放大检查**按钮、卡片底边、底栏/FAB、弹窗四处；
  对比图必须包含用户指出问题的原页面，不得只挑好看的。
