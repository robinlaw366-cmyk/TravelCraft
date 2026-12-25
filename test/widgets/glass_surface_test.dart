// ignore_for_file: deprecated_member_use
// 液态玻璃材质层测试：GlassSpec 参数、对比度、动效降级、胶囊滑动。
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/providers/theme_provider.dart';
import 'package:travelcraft/theme/app_tokens.dart';
import 'package:travelcraft/widgets/ui/glass_surface.dart';

double _lum(Color c) {
  double f(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

double _ratio(Color a, Color b) {
  final la = _lum(a), lb = _lum(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

GlassSpec _spec(
  AppTokens tokens, {
  GlassMode mode = GlassMode.liquid,
  GlassBackdrop backdrop = GlassBackdrop.plain,
  double density = 0,
  double? luminance,
  double emphasis = 0,
}) =>
    GlassSpec.resolve(
      mode: mode,
      tokens: tokens,
      backdrop: backdrop,
      density: density,
      backdropLuminance: luminance,
      emphasis: emphasis,
    );

void main() {
  group('GlassSpec 档位与预设', () {
    test('液态 blur/饱和度高于毛玻璃，不透明无模糊无镜面带', () {
      final liquid = _spec(AppTokens.light);
      final frosted = _spec(AppTokens.light, mode: GlassMode.frosted);
      final opaque = _spec(AppTokens.light, mode: GlassMode.opaque);
      expect(liquid.blur, greaterThan(frosted.blur));
      expect(liquid.saturation, greaterThan(frosted.saturation));
      expect(liquid.brightness, greaterThan(0));
      expect(opaque.blur, 0);
      expect(opaque.specularAlpha, 0);
      expect(opaque.topColor.a, 1);
      expect(frosted.topColor.a, greaterThan(liquid.topColor.a));
    });

    test('backdrop 预设 alpha 排序 plain<map<photo（浅深）', () {
      for (final tokens in [AppTokens.light, AppTokens.dark]) {
        final plain = _spec(tokens).topColor.a;
        final map = _spec(tokens, backdrop: GlassBackdrop.map).topColor.a;
        final photo = _spec(tokens, backdrop: GlassBackdrop.photo).topColor.a;
        expect(plain, lessThan(map));
        expect(map, lessThan(photo));
        // 底部更透，渐变透气感。
        final s = _spec(tokens, backdrop: GlassBackdrop.map);
        expect(s.bottomColor.a, lessThan(s.topColor.a));
      }
    });

    test('density 单调加浓且封顶', () {
      final a0 = _spec(AppTokens.light).topColor.a;
      final a5 = _spec(AppTokens.light, density: 0.5).topColor.a;
      final a1 = _spec(AppTokens.light, density: 1).topColor.a;
      expect(a0, lessThan(a5));
      expect(a5, lessThan(a1));
      expect(a1, lessThanOrEqualTo(0.94));
    });

    test('backdropLuminance 微调：浅色暗底加浓、深色亮底加浓', () {
      final lightDark = _spec(AppTokens.light, luminance: 0).topColor.a;
      final lightBright = _spec(AppTokens.light, luminance: 1).topColor.a;
      expect(lightDark, greaterThan(lightBright));
      final darkDark = _spec(AppTokens.dark, luminance: 0).topColor.a;
      final darkBright = _spec(AppTokens.dark, luminance: 1).topColor.a;
      expect(darkBright, greaterThan(darkDark));
    });

    test('emphasis 增强镜面带与边缘高光', () {
      final base = _spec(AppTokens.light);
      final pressed = _spec(AppTokens.light, emphasis: 1);
      expect(pressed.specularAlpha, greaterThan(base.specularAlpha));
      expect(pressed.edgeHighlightAlpha, greaterThan(base.edgeHighlightAlpha));
    });
  });

  group('对比度 ≥4.5:1（ink 对合成玻璃底）', () {
    // 代表性底图：plain=应用底，map=地图层色+品牌色，photo=极端明暗。
    Map<GlassBackdrop, List<Color>> backs(AppTokens t) => {
          GlassBackdrop.plain: [t.background, t.backgroundAlt, t.mapLand],
          GlassBackdrop.map: [
            t.mapWater,
            t.mapPark,
            t.mapSand,
            t.primary,
            t.accent,
          ],
          GlassBackdrop.photo: const [
            Color(0xFF000000),
            Color(0xFFFFFFFF),
            Color(0xFF283C5A),
            Color(0xFFF0DCB4),
          ],
        };

    for (final tokens in [AppTokens.light, AppTokens.dark]) {
      final name = tokens.isDark ? '深色' : '浅色';
      test('$name ink 全预设达标，inkSecondary plain/map 达标', () {
        for (final entry in backs(tokens).entries) {
          final spec = _spec(tokens, backdrop: entry.key);
          // 用更透的底色合成，最不利情况。
          for (final bg in entry.value) {
            final composite = glassCompositeOver(spec.bottomColor, bg);
            expect(_ratio(tokens.ink, composite), greaterThanOrEqualTo(4.5),
                reason: '$name ${entry.key} over $bg');
            // inkSecondary 只承诺 plain 与地图层色（瓦片非整块品牌色）；
            // ink 承诺全部代表性底图。
            if (entry.key == GlassBackdrop.plain ||
                (entry.key == GlassBackdrop.map &&
                    bg != tokens.primary &&
                    bg != tokens.accent)) {
              expect(_ratio(tokens.inkSecondary, composite),
                  greaterThanOrEqualTo(4.5),
                  reason: '$name inkSecondary ${entry.key} over $bg');
            }
          }
        }
      });
    }
  });

  group('颜色矩阵与 density 映射', () {
    test('glassColorMatrix 饱和度/亮度系数', () {
      final m = glassColorMatrix(1.8, 0.045);
      expect(m.length, 20);
      // 对角项 >1（增饱和），平移项 = brightness*255。
      expect(m[0], greaterThan(1));
      expect(m[6], greaterThan(1));
      expect(m[12], greaterThan(1));
      expect(m[4], closeTo(0.045 * 255, 0.001));
      expect(m[18], 1); // alpha 不变
      final identity = glassColorMatrix(1, 0);
      expect(identity[0], closeTo(1, 1e-9));
      expect(identity[1], closeTo(0, 1e-9));
    });

    test('glassDensityForOffset 边界与单调', () {
      expect(glassDensityForOffset(-10), 0);
      expect(glassDensityForOffset(0), 0);
      expect(glassDensityForOffset(70), closeTo(0.5, 0.01));
      expect(glassDensityForOffset(1000), 1);
    });
  });

  group('Widget 渲染与动效降级', () {
    Widget wrap(Widget child, {bool disableAnimations = false}) {
      return MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: disableAnimations),
          child: Scaffold(body: Center(child: child)),
        ),
      );
    }

    testWidgets('液态档有 BackdropFilter，不透明档没有', (tester) async {
      await tester.pumpWidget(wrap(const GlassSurface(
        mode: GlassMode.liquid,
        child: SizedBox(width: 100, height: 50),
      )));
      expect(find.byType(BackdropFilter), findsOneWidget);
      await tester.pumpWidget(wrap(const GlassSurface(
        mode: GlassMode.opaque,
        child: SizedBox(width: 100, height: 50),
      )));
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('GlassIconButton 按压形变，disableAnimations 时无形变', (tester) async {
      double scaleOf() {
        final transform =
            tester.widget<AnimatedScale>(find.byType(AnimatedScale));
        return transform.scale;
      }

      await tester.pumpWidget(wrap(GlassIconButton(
        icon: CupertinoIcons.map_fill,
        onTap: () {},
      )));
      expect(scaleOf(), 1);
      final gesture =
          await tester.startGesture(tester.getCenter(find.byType(Icon)));
      await tester.pump();
      expect(scaleOf(), lessThan(1));
      await gesture.up();
      await tester.pump();
      expect(scaleOf(), 1);

      await tester.pumpWidget(wrap(
        GlassIconButton(icon: CupertinoIcons.map_fill, onTap: () {}),
        disableAnimations: true,
      ));
      final g2 = await tester.startGesture(tester.getCenter(find.byType(Icon)));
      await tester.pump();
      expect(scaleOf(), 1, reason: '禁用动画时不应形变');
      await g2.up();
    });

    testWidgets('GlassNavBar 胶囊弹性滑动到选中项，禁用动画时长为 0', (tester) async {
      Widget bar(int index, {bool disable = false}) => wrap(
            SizedBox(
              width: 360,
              child: GlassNavBar(
                currentIndex: index,
                onTap: (_) {},
                tabs: const [
                  GlassNavTab(
                      icon: CupertinoIcons.map,
                      activeIcon: CupertinoIcons.map_fill,
                      label: '首页'),
                  GlassNavTab(
                      icon: CupertinoIcons.person,
                      activeIcon: CupertinoIcons.person_fill,
                      label: '我的'),
                ],
              ),
            ),
            disableAnimations: disable,
          );

      await tester.pumpWidget(bar(0));
      final capsule = find.byKey(const ValueKey('glass-nav-capsule'));
      final left0 = tester.getTopLeft(capsule).dx;
      final animated =
          tester.widget<AnimatedPositioned>(find.byType(AnimatedPositioned));
      expect(animated.curve, Curves.elasticOut);
      expect(animated.duration, greaterThan(Duration.zero));

      await tester.pumpWidget(bar(1));
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.getTopLeft(capsule).dx, greaterThan(left0 + 100));

      await tester.pumpWidget(bar(0, disable: true));
      final animatedOff =
          tester.widget<AnimatedPositioned>(find.byType(AnimatedPositioned));
      expect(animatedOff.duration, Duration.zero);
    });
  });
}
