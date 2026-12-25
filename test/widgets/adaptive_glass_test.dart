// ignore_for_file: deprecated_member_use
// adaptive_liquid_glass 接入测试：三档映射、形状映射、委托渲染。
// 取舍见 docs/design/liquid-glass-package.md。
import 'package:adaptive_liquid_glass/adaptive_liquid_glass.dart' as alg;
import 'package:adaptive_liquid_glass/glass_testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/providers/theme_provider.dart';
import 'package:travelcraft/widgets/ui/glass_surface.dart';

void main() {
  group('三档 → adaptive_liquid_glass 映射', () {
    test('liquid = Glass.regular + auto（iOS26 原生/15–25 shader）', () {
      final spec = GlassSurface.adaptiveSpecFor(GlassMode.liquid)!;
      expect(spec.mode, alg.GlassRenderMode.auto);
      expect(spec.glass.tintColor, isNull);
    });

    test('frosted = Glass.regular + shader（低强度磨砂）', () {
      final spec = GlassSurface.adaptiveSpecFor(GlassMode.frosted)!;
      expect(spec.mode, alg.GlassRenderMode.shader);
    });

    test('opaque 不进包（自研纯色零外影降级）', () {
      expect(GlassSurface.adaptiveSpecFor(GlassMode.opaque), isNull);
    });

    test('tint 透传为不透明 tint 色', () {
      final spec = GlassSurface.adaptiveSpecFor(
        GlassMode.liquid,
        tint: const Color(0x800C7563),
      )!;
      expect(spec.glass.tintColor!.a, 1);
    });

    test('形状：胶囊哨兵半径 → capsule，其余 → rect(r)', () {
      expect(
        GlassSurface.adaptiveShapeFor(BorderRadius.circular(999)),
        isA<alg.GlassShape>(),
      );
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
      GlassSurface.debugForceAdaptiveGlass = true;
      GlassTesting.setUp(platform: TargetPlatform.iOS, iosMajorVersion: 18);
    });
    tearDown(() {
      GlassSurface.debugForceAdaptiveGlass = false;
      GlassTesting.reset();
    });

    testWidgets('liquid 档渲染包的 LiquidGlass，内容可见', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: GlassSurface(
                mode: GlassMode.liquid,
                padding: EdgeInsets.all(16),
                child: Text('玻璃'),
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

    testWidgets('opaque 档不进包，自研纯色', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: GlassSurface(
                mode: GlassMode.opaque,
                padding: EdgeInsets.all(16),
                child: Text('纯色'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(alg.LiquidGlass), findsNothing);
      expect(find.text('纯色'), findsOneWidget);
    });
  });
}
