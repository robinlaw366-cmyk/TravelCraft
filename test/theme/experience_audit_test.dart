import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 体验共享原则源码审计（规格第八节视觉条）：深色靠令牌不硬编码、
/// 热区不缩小、字阶收敛。新增例外必须在此注明原因（品牌/封面艺术色）。
void main() {
  final libDir = Directory('lib');
  final dartFiles = libDir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  String rel(File f) => f.path.replaceAll('\\', '/');

  test('Color(0x…) 只允许在令牌/封面艺术/品牌色文件', () {
    // 例外：theme 令牌定义、预设封面渐变、像素头像艺术色、
    // 登录页微信品牌绿（第三方品牌色，文件内已注明）。
    const allowed = {
      'lib/config/preset_assets.dart',
      'lib/screens/auth/login_page_v2.dart',
      'lib/widgets/common/pixel_avatar.dart',
      'lib/screens/journal/journal_canvas.dart', // 手账纸面/拼贴艺术色
    };
    final offenders = <String>[];
    for (final file in dartFiles) {
      final path = rel(file);
      if (path.startsWith('lib/theme/') || allowed.contains(path)) continue;
      if (file.readAsStringSync().contains('Color(0x')) {
        offenders.add(path);
      }
    }
    expect(offenders, isEmpty, reason: '硬编码颜色应收敛到 AppTokens: $offenders');
  });

  test('Colors.white/black 只允许在封面/渐变/标记艺术面', () {
    // 例外均为「彩色/图片底上的白字白图标」艺术面，深浅色一致可读；
    // 普通界面文字/底色必须走令牌（onPrimary/onAccent/ink 等）。
    const allowed = {
      'lib/screens/auth/login_page_v2.dart', // 微信绿按钮/勾选框白图标
      'lib/screens/home/home_page_content.dart', // 封面缩略图白图标
      'lib/screens/profile/profile_page_content.dart', // 渐变头图高光
      'lib/screens/splash/splash_page.dart', // 品牌渐变底白字
      'lib/widgets/common/avatar_picker.dart', // 头像图上白图标
      'lib/widgets/common/cover_picker.dart', // 封面图上白字/遮罩
      'lib/widgets/guide/share_image_card.dart', // 分享图渐变底白字
      'lib/widgets/map_widget.dart', // 地图标记序号白字
      'lib/widgets/ui/glass_surface.dart', // 不透明玻璃兜底面
      'lib/widgets/ui/ios_grouped_list.dart', // 彩色图标砖白图标
      'lib/widgets/ui_v2/feature/card_item_widget.dart', // 封面卡白字
      'lib/widgets/ui_v2/feature/guide_card.dart', // 封面卡白字/遮罩
      'lib/widgets/ui_v2/feature/winding_timeline/winding_timeline.dart',
      'lib/screens/journal/journal_canvas.dart', // 照片白边（拼贴艺术面）
    };
    final offenders = <String>[];
    for (final file in dartFiles) {
      final path = rel(file);
      if (path.startsWith('lib/theme/') || allowed.contains(path)) continue;
      final content = file.readAsStringSync();
      if (content.contains('Colors.white') ||
          content.contains('Colors.black')) {
        offenders.add(path);
      }
    }
    expect(offenders, isEmpty,
        reason: 'Colors.white/black 应走令牌或在此登记艺术面例外: $offenders');
  });

  test('热区不缩小：禁用 VisualDensity.compact 于图标按钮', () {
    final offenders = <String>[];
    for (final file in dartFiles) {
      if (file.readAsStringSync().contains('VisualDensity.compact')) {
        offenders.add(rel(file));
      }
    }
    expect(offenders, isEmpty, reason: 'compact 会把热区压到 44 以下: $offenders');
  });

  test('字阶收敛到既定阶梯', () {
    // iOS 字阶：10/11 辅助、12/13 次文、14/15 正文、16/17 强调、
    // 18/20 标题、22/24/28 大标题、34 页面大标题。
    // 例外：启动页品牌字 36、分享图艺术字 21。
    const allowedSizes = {
      '10',
      '11',
      '12',
      '13',
      '14',
      '15',
      '16',
      '17',
      '18',
      '20',
      '22',
      '24',
      '28',
      '34',
    };
    const exceptionFiles = {
      'lib/screens/splash/splash_page.dart',
      'lib/widgets/guide/share_image_card.dart',
    };
    final pattern = RegExp(r'fontSize: (\d+)');
    final offenders = <String>[];
    for (final file in dartFiles) {
      final path = rel(file);
      if (exceptionFiles.contains(path)) continue;
      for (final match in pattern.allMatches(file.readAsStringSync())) {
        if (!allowedSizes.contains(match.group(1))) {
          offenders.add('$path fontSize ${match.group(1)}');
        }
      }
    }
    expect(offenders, isEmpty, reason: '字号应收敛到字阶: $offenders');
  });

  test('玻璃图标钮热区恒 ≥44（源码守卫）', () {
    final content =
        File('lib/widgets/ui/glass_surface.dart').readAsStringSync();
    expect(content, contains('widget.size < 44 ? 44'));
  });
}
