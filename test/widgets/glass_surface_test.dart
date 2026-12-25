// ignore_for_file: deprecated_member_use
// 玻璃组件测试：材质全委托 adaptive_liquid_glass（见
// adaptive_glass_test.dart 的三档映射），这里测布局组件的渲染、
// 按压形变、胶囊滑动与动效降级。
import 'package:adaptive_liquid_glass/adaptive_liquid_glass.dart' as alg;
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

void main() {
  test('不透明档实色表面（tokens.card）上 ink 对比度 ≥4.5（浅深）', () {
    for (final t in [AppTokens.light, AppTokens.dark]) {
      expect(_ratio(t.ink, t.card), greaterThanOrEqualTo(4.5));
    }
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

    testWidgets('三档都渲染包的 LiquidGlass，无自绘 BackdropFilter', (tester) async {
      await tester.pumpWidget(wrap(const GlassSurface(
        mode: GlassMode.liquid,
        child: SizedBox(width: 100, height: 50),
      )));
      expect(find.byType(alg.LiquidGlass), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
      for (final mode in [GlassMode.frosted, GlassMode.opaque]) {
        await tester.pumpWidget(wrap(GlassSurface(
          mode: mode,
          child: const SizedBox(width: 100, height: 50),
        )));
        expect(find.byType(alg.LiquidGlass), findsOneWidget,
            reason: '$mode 也应走包内材质');
        expect(find.byType(BackdropFilter), findsNothing);
      }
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

    testWidgets('GlassNavBar 胶囊 spring 滑动到选中项，减少动态更温和不全关', (tester) async {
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
      expect(animated.duration.inMilliseconds, lessThan(300));
      expect(animated.duration, greaterThan(Duration.zero));

      await tester.pumpWidget(bar(1));
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.getTopLeft(capsule).dx, greaterThan(left0 + 100));

      await tester.pumpWidget(bar(0, disable: true));
      final animatedOff =
          tester.widget<AnimatedPositioned>(find.byType(AnimatedPositioned));
      expect(animatedOff.duration, greaterThan(Duration.zero));
      expect(animatedOff.duration, lessThan(animated.duration));
    });
  });
}
