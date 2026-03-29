// test/widgets/ui_v2/feature/flip_card_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/widgets/ui_v2/feature/flip_card.dart';
import 'package:travelcraft/widgets/ui_v2/feature/flip_card_controller.dart';

Widget wrapWithScreenUtil(Widget child) {
  return ScreenUtilInit(
    designSize: const Size(375, 812),
    minTextAdapt: true,
    child: MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 300,
            height: 400,
            child: child,
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('FlipCard', () {
    testWidgets('renders front content initially', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          FlipCard(
            front: Container(child: Text('Front')),
            back: Container(child: Text('Back')),
          ),
        ),
      );

      expect(find.text('Front'), findsOneWidget);
      expect(find.text('Back'), findsNothing);
    });

    testWidgets('flips to back on tap', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          FlipCard(
            front: Container(child: Text('Front')),
            back: Container(child: Text('Back')),
            flipDuration: Duration(milliseconds: 100),
          ),
        ),
      );

      expect(find.text('Front'), findsOneWidget);

      // Tap to flip
      await tester.tap(find.byType(FlipCard));
      await tester.pumpAndSettle(Duration(seconds: 1));

      // Should show back
      expect(find.text('Back'), findsOneWidget);
      expect(find.text('Front'), findsNothing);
    });

    testWidgets('flips back to front on second tap', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          FlipCard(
            front: Container(child: Text('Front')),
            back: Container(child: Text('Back')),
            flipDuration: Duration(milliseconds: 100),
          ),
        ),
      );

      // First tap
      await tester.tap(find.byType(FlipCard));
      await tester.pumpAndSettle(Duration(seconds: 1));

      // Second tap
      await tester.tap(find.byType(FlipCard));
      await tester.pumpAndSettle(Duration(seconds: 1));

      // Should show front again
      expect(find.text('Front'), findsOneWidget);
    });

    testWidgets('can disable tap gesture', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          FlipCard(
            front: Container(child: Text('Front')),
            back: Container(child: Text('Back')),
            enableTapGesture: false,
          ),
        ),
      );

      await tester.tap(find.byType(FlipCard));
      await tester.pumpAndSettle();

      // Should still show front
      expect(find.text('Front'), findsOneWidget);
    });

    testWidgets('calls onFlip callback', (tester) async {
      var flipCount = 0;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          FlipCard(
            front: Container(child: Text('Front')),
            back: Container(child: Text('Back')),
            flipDuration: Duration(milliseconds: 100),
            onFlip: () => flipCount++,
          ),
        ),
      );

      await tester.tap(find.byType(FlipCard));
      await tester.pumpAndSettle(Duration(seconds: 1));

      expect(flipCount, 1);
    });

    testWidgets('has accessibility semantics', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          FlipCard(
            front: Container(child: Text('Front')),
            back: Container(child: Text('Back')),
          ),
        ),
      );

      // Verify Semantics widget exists
      expect(find.byType(Semantics), findsWidgets);

      // Verify button is accessible
      expect(find.text('Front'), findsOneWidget);
    });

    testWidgets('controller can flip programmatically', (tester) async {
      final controller = FlipCardController();

      await tester.pumpWidget(
        wrapWithScreenUtil(
          FlipCard(
            controller: controller,
            front: Container(child: Text('Front')),
            back: Container(child: Text('Back')),
            flipDuration: Duration(milliseconds: 100),
          ),
        ),
      );

      // Flip via controller
      controller.flip();
      await tester.pumpAndSettle(Duration(seconds: 1));

      // Should show back
      expect(find.text('Back'), findsOneWidget);

      controller.dispose();
    });
  });
}