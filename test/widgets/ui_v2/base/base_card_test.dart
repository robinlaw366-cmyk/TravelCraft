// test/widgets/ui_v2/base/base_card_test.dart
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/widgets/ui_v2/base/base_card.dart';
import 'package:travelcraft/theme/design_tokens.dart';

Widget wrapWithScreenUtil(Widget child) {
  return ScreenUtilInit(
    designSize: const Size(375, 812),
    minTextAdapt: true,
    child: MaterialApp(
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: child,
        ),
      ),
    ),
  );
}

void main() {
  group('BaseCard', () {
    testWidgets('renders child content', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            child: Text('Card Content'),
          ),
        ),
      );

      expect(find.text('Card Content'), findsOneWidget);
    });

    testWidgets('has cream white background by default', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            child: Text('Test'),
          ),
        ),
      );

      final container = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byType(BaseCard),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );

      final decoration = container.decoration as BoxDecoration;
      expect(decoration.color, DesignTokens.creamWhite);
    });

    testWidgets('accepts custom background color', (tester) async {
      const customColor = Colors.blue;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            backgroundColor: customColor,
            child: Text('Test'),
          ),
        ),
      );

      final container = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byType(BaseCard),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );

      final decoration = container.decoration as BoxDecoration;
      expect(decoration.color, customColor);
    });

    testWidgets('has rounded corners (16dp by default)', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            child: Text('Test'),
          ),
        ),
      );

      final container = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byType(BaseCard),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );

      final decoration = container.decoration as BoxDecoration;
      expect(decoration.borderRadius,
          BorderRadius.circular(DesignTokens.radiusLg));
    });

    testWidgets('accepts custom border radius', (tester) async {
      const customRadius = 24.0;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            borderRadius: customRadius,
            child: Text('Test'),
          ),
        ),
      );

      final container = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byType(BaseCard),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );

      final decoration = container.decoration as BoxDecoration;
      expect(decoration.borderRadius, BorderRadius.circular(customRadius));
    });

    testWidgets('applies default padding', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            child: Text('Test'),
          ),
        ),
      );

      // Find the Padding widget that is a descendant of AnimatedScale
      final padding = tester.widget<Padding>(
        find
            .descendant(
              of: find.byType(AnimatedScale),
              matching: find.byType(Padding),
            )
            .first,
      );

      expect(padding.padding, EdgeInsets.all(DesignTokens.spacingMd));
    });

    testWidgets('accepts custom padding', (tester) async {
      const customPadding = EdgeInsets.all(24.0);

      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            padding: customPadding,
            child: Text('Test'),
          ),
        ),
      );

      final padding = tester.widget<Padding>(
        find
            .descendant(
              of: find.byType(AnimatedScale),
              matching: find.byType(Padding),
            )
            .first,
      );

      expect(padding.padding, customPadding);
    });

    testWidgets('calls onTap when tapped', (tester) async {
      var tapped = false;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            onTap: () => tapped = true,
            child: Text('Tap Me'),
          ),
        ),
      );

      await tester.tap(find.byType(BaseCard));
      expect(tapped, true);
    });

    testWidgets('calls onLongPress when long pressed', (tester) async {
      var longPressed = false;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            onLongPress: () => longPressed = true,
            child: Text('Long Press Me'),
          ),
        ),
      );

      await tester.longPress(find.byType(BaseCard));
      expect(longPressed, true);
    });

    testWidgets('grouped card has no shadow (bg-difference layering)',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            child: Text('Test'),
          ),
        ),
      );

      final container = tester.widget<AnimatedContainer>(
        find
            .descendant(
              of: find.byType(BaseCard),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );

      final decoration = container.decoration as BoxDecoration;
      // iOS 分组卡零外阴影：靠与分组底的底色差分层。
      expect(decoration.boxShadow ?? const [], isEmpty);
    });

    testWidgets('handles complex child widgets', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.star_fill),
                SizedBox(height: 8),
                Text('Title'),
                Text('Subtitle'),
              ],
            ),
          ),
        ),
      );

      expect(find.byIcon(CupertinoIcons.star_fill), findsOneWidget);
      expect(find.text('Title'), findsOneWidget);
      expect(find.text('Subtitle'), findsOneWidget);
    });

    testWidgets('can be nested', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            child: BaseCard(
              child: Text('Nested'),
            ),
          ),
        ),
      );

      expect(find.text('Nested'), findsOneWidget);
      expect(find.byType(BaseCard), findsNWidgets(2));
    });

    testWidgets('scale animation on tap', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            onTap: () {},
            child: Text('Test'),
          ),
        ),
      );

      // Find ScaleTransition widgets
      expect(find.byType(ScaleTransition), findsWidgets);

      // Tap to trigger animation
      final gesture = await tester.press(find.byType(BaseCard));
      await tester.pump();

      // Animation should be running
      // There are multiple ScaleTransition widgets, just verify they exist
      expect(find.byType(ScaleTransition), findsWidgets);

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('renders without tap callback', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            child: Text('No Tap'),
          ),
        ),
      );

      expect(find.text('No Tap'), findsOneWidget);
      // Should not find gesture detector with tap handlers
      final gestureDetector =
          tester.widget<GestureDetector>(find.byType(GestureDetector));
      expect(gestureDetector.onTap, isNull);
    });

    testWidgets('supports haptic feedback', (tester) async {
      // Test that card renders with haptic feedback enabled (default)
      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            onTap: () {},
            enableHapticFeedback: true,
            child: Text('Test'),
          ),
        ),
      );

      expect(find.text('Test'), findsOneWidget);
    });

    testWidgets('can disable haptic feedback', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          BaseCard(
            onTap: () {},
            enableHapticFeedback: false,
            child: Text('Test'),
          ),
        ),
      );

      expect(find.text('Test'), findsOneWidget);
    });
  });
}
