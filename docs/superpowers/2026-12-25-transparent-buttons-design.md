# 按钮透明化设计（2026-12-25）

用户反馈：按钮改用透明，橄榄绿（青绿主色）太突兀。

## 方案
- 按钮（主/次/图标/Tab 选中/FAB/弹窗确认）从实心青绿改为半透明青绿 tint
  （10–22%）+ 深青绿文字/图标 + 玻璃高光边，复用令牌。
- 大面积青绿渐变（登录/启动全屏、副驾卡、个人/足迹头卡、Tab 指示器、
  图标砖）收敛为浅薄荷/地图氛围渐变或 tint，文字改墨色/深青绿。
- 青绿只保留：文字、图标、选中指示、小徽章、路线相关小面积。
- 主色色值不改（守预想图令牌），靠降低填充面积与不透明度收敛突兀感。
- 对比度：按钮文字对 tint 合成底 ≥4.5:1，单测守住；触控区 ≥44。
- 深色同步；不透明玻璃档下按钮用浅青绿容器底，仍清晰。

## 计划
1. 令牌新增 buttonTint/buttonTintStrong/buttonForeground/buttonBorder + 测试。
2. 主题 Elevated/Filled/Outlined/FAB/Segmented/Switch/Checkbox 收敛。
3. PrimaryButton/SecondaryButton 改 tint 玻璃。
4. 清理各页内联 backgroundColor: primary 与大面积 primaryGradient。
5. analyze/test、重截、按钮新旧对比图、推送。
