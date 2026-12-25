import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../../theme/app_tokens.dart';

/// iOS 内嵌分组列表组件（设置/个人中心共用）。
///
/// 形态：分组底上白色圆角 16 分组卡（靠底色差分层，无描边无阴影），
/// 行高约 48、小图标砖 29×29 圆角 7（muted 彩色底 + 白色细线图标）、
/// 发丝分隔线内缩到标题处、chevron 灰色、选中态只勾选/着色不整行填充。

/// 分组标题：13 次级色，左内缩与卡片对齐。
class IosSectionHeader extends StatelessWidget {
  final String text;
  const IosSectionHeader(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
      child: Text(
        text,
        style: TextStyle(fontSize: 13, color: context.tokens.inkSecondary),
      ),
    );
  }
}

/// 分组卡容器：白/深灰圆角 16，裁剪子行。
class IosGroupedCard extends StatelessWidget {
  final List<Widget> children;
  const IosGroupedCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Column(children: children),
      ),
    );
  }
}

/// 分组内发丝分隔线：内缩到标题起始处（16 边距 + 29 砖 + 12 间距）。
class IosRowDivider extends StatelessWidget {
  const IosRowDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 0.5,
      thickness: 0.5,
      indent: 57,
      color: context.tokens.outlineSoft,
    );
  }
}

/// 29×29 圆角 7 图标砖：muted 彩色底 + 白色 Cupertino 细线图标。
class IosIconBrick extends StatelessWidget {
  final IconData icon;
  final Color color;
  const IosIconBrick({super.key, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 29,
      height: 29,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Icon(icon, size: 17, color: Colors.white),
    );
  }
}

/// 分组行：图标砖 + 标题（17 regular）+ 可选副标题（13 次级）+
/// 右侧控件（chevron / 勾选 / Switch / 自定义）。
class IosListRow extends StatelessWidget {
  final IconData icon;
  final Color brickColor;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  /// 右侧自定义控件；为空时按 [showChevron]/[selected] 推导。
  final Widget? trailing;
  final bool showChevron;

  /// 选中态：右侧主色勾选（不用整行填充）。
  final bool selected;

  /// 危险行（退出/删除）：标题着错误色。
  final bool destructive;

  const IosListRow({
    super.key,
    required this.icon,
    required this.brickColor,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.showChevron = false,
    this.selected = false,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final Widget? right = trailing ??
        (selected
            ? Icon(CupertinoIcons.checkmark, size: 18, color: t.primary)
            : showChevron
                ? Icon(CupertinoIcons.chevron_right, size: 15, color: t.inkHint)
                : null);
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: title,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                IosIconBrick(icon: icon, color: brickColor),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 17,
                          color: destructive ? t.error : t.ink,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: TextStyle(fontSize: 13, color: t.inkSecondary),
                        ),
                    ],
                  ),
                ),
                if (right != null) right,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
