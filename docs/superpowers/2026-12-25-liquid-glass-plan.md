# 液态玻璃质感增强实施计划

分支：`feat/liquid-glass`。方法：TDD（先写失败测试再实现），
最后 verification（analyze + 全量 test + 截图逐张检查）后开 PR 自行合并。
设计见 `2026-12-25-liquid-glass-design.md`。

## 任务清单

1. **测试先行** `test/widgets/glass_surface_test.dart`
   - GlassSpec：三档 blur/alpha 排序、backdrop 预设 alpha 排序
     （plain<map<photo）、density 单调加浓、luminance 微调方向、
     emphasis 增强镜面带。
   - 对比度：ink 对合成底 ≥4.5（plain/map/photo 代表性底图 × 浅深），
     inkSecondary 对 plain/map 现实底图 ≥4.5。
   - 矩阵：饱和度/亮度系数；density 映射边界。
   - Widget：液态有 BackdropFilter.grouped、不透明无；GlassIconButton
     按压 scale 与 disableAnimations 无形变；GlassNavBar 胶囊位置
     随选中滑动、禁用动画时长 0。
   - 先跑确认红（编译失败/断言失败）。
2. **材质层** `lib/widgets/ui/glass_surface.dart` 重写：
   GlassBackdrop、GlassSpec、glassColorMatrix、glassDensityForOffset、
   squircle 路径、边缘渐变描边+内阴影 painter、镜面带、
   GlassSurface 新参数（backdrop/density/backdropLuminance/emphasis，
   全部可选向后兼容）、GlassIconButton 按压形变、GlassNavBar 弹性胶囊、
   GlassDialog + showGlassModalBottomSheet 助手。
3. **应用面**：
   - main_page：GlassNavBar + 创建按钮玻璃环 + BackdropGroup +
     创建菜单玻璃 sheet + 登录过期玻璃对话框。
   - guide_detail：顶栏 density 随滚动。
   - location_picker：BackdropGroup + backdrop: map（顶栏/搜索框）。
   - home 搜索框玻璃化；ConfirmDialog 玻璃化；创建攻略 sheet 玻璃化。
   - app_themes chipTheme 选中态玻璃观感。
   - settings 预览繁忙背景。
4. **截图** harness 新增 30–35（繁忙彩色底衬托），PNG 输出到
   `~/workspace/goals/travelcraft/files/`，逐张检查。
5. **文档**：README 性能说明更新（grouped 共享采样、单屏受控、
   真机帧率未验证、shader 取舍指向设计文档）。
6. **验证与交付**：analyze 0/0、test 全过；推送前核查无密钥；
   开 PR 并合并；更新 progress.md。

## 环境

```bash
export PATH=$HOME/flutter/bin:$PATH PUB_HOSTED_URL=https://pub.flutter-io.cn TAR_OPTIONS=--no-same-owner
```
