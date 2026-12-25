// iOS 贴切度再设计审计：守住自审清单（docs/design/ios-fidelity-audit.md）
// 的核心形态，防止回潮到全屏薄荷染色 / Material 形态。
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/theme/app_themes.dart';
import 'package:travelcraft/theme/app_tokens.dart';

double _saturation(Color c) {
  final channels = [c.r, c.g, c.b]..sort();
  return channels.last - channels.first;
}

void main() {
  group('色彩：暖纸体系，青绿只点缀', () {
    test('浅色暖纸底低饱和、纸卡靠底色差分层', () {
      const t = AppTokens.light;
      expect(t.background, const Color(0xFFF7F2E9));
      expect(_saturation(t.background), lessThan(0.09),
          reason: '暖纸低饱和：底色通道差须克制');
      expect(t.card, const Color(0xFFFBF6EC));
      expect(t.cardShadow, isEmpty, reason: '分组卡零外阴影');
    });
    test('深色深纸底 + 深纸卡', () {
      const t = AppTokens.dark;
      expect(t.background, const Color(0xFF211B15));
      expect(t.card, const Color(0xFF2A231B));
      expect(t.cardAlt, const Color(0xFF332A20));
    });
    test('卡片圆角收至 16', () {
      expect(AppRadius.card, 16);
    });
  });

  group('字体层级：iOS 字阶', () {
    final theme = AppThemes.lightTheme;
    test('34/28/22/17/15/13 + 字重收敛', () {
      expect(theme.textTheme.displaySmall?.fontSize, 34);
      expect(theme.textTheme.displaySmall?.fontWeight, FontWeight.w700);
      expect(theme.textTheme.displaySmall?.letterSpacing, lessThan(0));
      expect(theme.textTheme.headlineMedium?.fontSize, 28);
      expect(theme.textTheme.headlineSmall?.fontSize, 22);
      expect(theme.textTheme.headlineSmall?.fontWeight, FontWeight.w600);
      expect(theme.textTheme.bodyLarge?.fontSize, 17);
      expect(theme.textTheme.bodyLarge?.fontWeight, FontWeight.normal);
      expect(theme.textTheme.bodyMedium?.fontSize, 15);
      expect(theme.textTheme.bodySmall?.fontSize, 13);
    });
    test('顶栏左对齐标题 17 semibold', () {
      expect(theme.appBarTheme.centerTitle, isFalse);
      expect(theme.appBarTheme.titleTextStyle?.fontSize, 17);
      expect(theme.appBarTheme.titleTextStyle?.fontWeight, FontWeight.w600);
    });
  });

  group('控件形态', () {
    final theme = AppThemes.lightTheme;
    test('分段灰轨道白滑块、无描边', () {
      final style = theme.segmentedButtonTheme.style!;
      expect(style.backgroundColor?.resolve(<WidgetState>{}),
          AppTokens.light.backgroundAlt);
      expect(style.backgroundColor?.resolve({WidgetState.selected}),
          AppTokens.light.card);
      expect(style.side?.resolve(<WidgetState>{}), BorderSide.none);
    });
    test('列表选中无整行填充、行高 48、发丝分隔', () {
      expect(theme.listTileTheme.selectedTileColor, Colors.transparent);
      expect(theme.listTileTheme.minTileHeight, 48);
      expect(theme.dividerTheme.thickness, 0.5);
    });
    test('输入框浅灰填充圆角 10 无描边', () {
      expect(theme.inputDecorationTheme.fillColor, AppTokens.light.cardAlt);
      final border =
          theme.inputDecorationTheme.enabledBorder as OutlineInputBorder;
      expect(border.borderRadius, BorderRadius.circular(10));
      expect(border.borderSide, BorderSide.none);
    });
  });

  group('源码审计：图标与字重不回潮', () {
    final libFiles = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();

    test('全 lib 无 Material Icons（统一 CupertinoIcons 细线）', () {
      final offenders = <String>[];
      final materialIcon = RegExp(r'(?<![A-Za-z])Icons\.');
      for (final f in libFiles) {
        if (materialIcon.hasMatch(f.readAsStringSync())) {
          offenders.add(f.path);
        }
      }
      expect(offenders, isEmpty, reason: 'Material 图标残留: $offenders');
    });

    test('无竖三点 more_vert（更多按钮横三点 ellipsis）', () {
      for (final f in libFiles) {
        expect(f.readAsStringSync().contains('more_vert'), isFalse,
            reason: f.path);
      }
    });

    test('核心页无 FontWeight.bold 到处加粗（大标题用 w700）', () {
      const core = [
        'lib/screens/home/home_page_content.dart',
        'lib/screens/guide/guide_detail_page.dart',
        'lib/screens/guide/today_copilot_page.dart',
        'lib/screens/profile/profile_page_content.dart',
        'lib/screens/profile/settings_page.dart',
        'lib/screens/auth/login_page_v2.dart',
        'lib/screens/main/main_page.dart',
      ];
      for (final path in core) {
        expect(
            File(path).readAsStringSync().contains('FontWeight.bold'), isFalse,
            reason: path);
      }
    });
  });
}
