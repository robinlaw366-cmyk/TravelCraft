// ignore_for_file: deprecated_member_use
// adaptive_liquid_glass 全量切换测试：三档全部进包（用户要求只保留
// 原生/包内材质），形状映射、委托渲染。取舍见
// docs/design/liquid-glass-package.md。
import 'package:adaptive_liquid_glass/adaptive_liquid_glass.dart' as alg;
import 'package:adaptive_liquid_glass/glass_testing.dart';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/providers/theme_provider.dart';
import 'package:travelcraft/widgets/ui/glass_surface.dart';

void main() {
  group('三档 → adaptive_liquid_glass 映射（全进包）', () {
    test('liquid iOS = Glass.regular + auto（26 原生/15–25 shader）', () {
      final spec = GlassSurface.adaptiveSpecFor(
        GlassMode.liquid,
        platform: TargetPlatform.iOS,
      );
      expect(spec.mode, alg.GlassRenderMode.auto);
      expect(spec.glass.variant, alg.GlassVariant.regular);
      expect(spec.glass.tintColor, isNull);
    });

    test('liquid Android = Glass.clear + auto（Material 路径 elevation 0）', () {
      final spec = GlassSurface.adaptiveSpecFor(
        GlassMode.liquid,
        platform: TargetPlatform.android,
      );
      expect(spec.mode, alg.GlassRenderMode.auto);
      // 包的 Material 路径 regular 硬编码 elevation 1，clear 为 0，
      // 非 iOS 用 clear 守零外影规范。
      expect(spec.glass.variant, alg.GlassVariant.clear);
    });

    test('frosted = Glass.frosted + 表面色 tint + auto，不强制 shader', () {
      final spec = GlassSurface.adaptiveSpecFor(
        GlassMode.frosted,
        surface: const Color(0xFFFFFFFF),
        platform: TargetPlatform.iOS,
      );
      expect(spec.mode, alg.GlassRenderMode.auto);
      expect(spec.glass.variant, alg.GlassVariant.regular);
      expect(spec.glass.tintColor!.a, closeTo(0.55, 0.01));
    });

    test('opaque = Glass.clear.materialSurface(实色) + material', () {
      final spec = GlassSurface.adaptiveSpecFor(
        GlassMode.opaque,
        surface: const Color(0x80FFFFFF),
        platform: TargetPlatform.iOS,
      );
      expect(spec.mode, alg.GlassRenderMode.material);
      expect(spec.glass.variant, alg.GlassVariant.clear);
      expect(spec.glass.materialSurfaceColor!.a, 1);
    });

    test('tint 透传且保留 alpha（tint 强度）', () {
      final spec = GlassSurface.adaptiveSpecFor(
        GlassMode.liquid,
        tint: const Color(0x800C7563),
        platform: TargetPlatform.iOS,
      );
      expect(spec.glass.tintColor!.a, closeTo(0.5, 0.01));
    });

    test('interactive 透传包的按压响应', () {
      final spec = GlassSurface.adaptiveSpecFor(
        GlassMode.liquid,
        platform: TargetPlatform.iOS,
        interactive: true,
      );
      expect(spec.glass.isInteractive, isTrue);
    });

    test('形状：胶囊哨兵半径 → capsule，其余 → rect(r)', () {
      expect(
        GlassSurface.adaptiveShapeFor(BorderRadius.circular(999))
            .resolveRadius(const Size(300, 64)),
        32,
      );
      expect(
        GlassSurface.adaptiveShapeFor(BorderRadius.circular(20))
            .resolveRadius(const Size(300, 200)),
        20,
      );
    });
  });

  group('委托渲染', () {
    setUp(() {
      GlassTesting.setUp(platform: TargetPlatform.iOS, iosMajorVersion: 18);
    });
    tearDown(GlassTesting.reset);

    for (final mode in GlassMode.values) {
      testWidgets('$mode 档渲染包的 LiquidGlass，内容可见', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: GlassSurface(
                  mode: mode,
                  padding: const EdgeInsets.all(16),
                  child: const Text('玻璃'),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(alg.LiquidGlass), findsOneWidget);
        expect(find.text('玻璃'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  test('源码审计：lib 无自研玻璃回潮（BackdropFilter/GlassSpec）', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final src = entity.readAsStringSync();
      if (src.contains('BackdropFilter(') || src.contains('class GlassSpec')) {
        offenders.add(entity.path);
      }
    }
    expect(offenders, isEmpty,
        reason: '玻璃材质只保留 adaptive_liquid_glass 包内实现：$offenders');
  });
}
