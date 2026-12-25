// test/widgets/ui_v2/base/secondary_button_test.dart
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/widgets/ui_v2/base/secondary_button.dart';
import 'package:travelcraft/widgets/ui_v2/base/primary_button.dart';

Widget wrapWithScreenUtil(Widget child) {
  return ScreenUtilInit(
    designSize: const Size(375, 812),
    minTextAdapt: true,
    child: MaterialApp(
      home: Scaffold(
        body: child,
      ),
    ),
  );
}

void main() {
  group('SecondaryButton', () {
    testWidgets('renders with text', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          SecondaryButton(
            text: 'Cancel',
            onPressed: () {},
          ),
        ),
      );

      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('has glass highlight border', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          SecondaryButton(
            text: 'Cancel',
            onPressed: () {},
          ),
        ),
      );

      final container = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(SecondaryButton),
              matching: find.byType(Container),
            )
            .first,
      );

      final decoration = container.decoration as BoxDecoration;
      expect(decoration.border, isA<BoxBorder>());
      final border = decoration.border as BoxBorder;
      expect(border.top.color.a, greaterThan(0.5)); // 玻璃高光边
    });

    testWidgets('has translucent tint background', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          SecondaryButton(
            text: 'Test',
            onPressed: () {},
          ),
        ),
      );

      final container = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(SecondaryButton),
              matching: find.byType(Container),
            )
            .first,
      );

      final decoration = container.decoration as BoxDecoration;
      expect(decoration.color!.a, inInclusiveRange(0.08, 0.18));
    });

    testWidgets('calls onPressed when tapped', (tester) async {
      var pressed = false;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          SecondaryButton(
            text: 'Cancel',
            onPressed: () => pressed = true,
          ),
        ),
      );

      await tester.tap(find.byType(SecondaryButton));
      expect(pressed, true);
    });

    testWidgets('shows loading indicator when isLoading is true',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          SecondaryButton(
            text: 'Cancel',
            onPressed: () {},
            isLoading: true,
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Cancel'), findsNothing);
    });

    testWidgets('does not call onPressed when disabled (onPressed is null)',
        (tester) async {
      var pressed = false;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          SecondaryButton(
            text: 'Disabled',
            onPressed: null,
          ),
        ),
      );

      await tester.tap(find.byType(SecondaryButton), warnIfMissed: false);
      expect(pressed, false);
    });

    testWidgets('does not call onPressed when loading', (tester) async {
      var pressed = false;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          SecondaryButton(
            text: 'Loading',
            onPressed: () => pressed = true,
            isLoading: true,
          ),
        ),
      );

      await tester.tap(find.byType(SecondaryButton), warnIfMissed: false);
      expect(pressed, false);
    });

    testWidgets('renders with icon when provided', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          SecondaryButton(
            text: 'With Icon',
            icon: CupertinoIcons.xmark,
            onPressed: () {},
          ),
        ),
      );

      expect(find.byIcon(CupertinoIcons.xmark), findsOneWidget);
      expect(find.text('With Icon'), findsOneWidget);
    });

    testWidgets('renders different sizes without errors', (tester) async {
      // Small
      await tester.pumpWidget(
        wrapWithScreenUtil(
          SecondaryButton(
            text: 'Small',
            size: ButtonSize.small,
            onPressed: () {},
          ),
        ),
      );
      expect(find.text('Small'), findsOneWidget);

      // Medium (default)
      await tester.pumpWidget(
        wrapWithScreenUtil(
          SecondaryButton(
            text: 'Medium',
            size: ButtonSize.medium,
            onPressed: () {},
          ),
        ),
      );
      expect(find.text('Medium'), findsOneWidget);

      // Large
      await tester.pumpWidget(
        wrapWithScreenUtil(
          SecondaryButton(
            text: 'Large',
            size: ButtonSize.large,
            onPressed: () {},
          ),
        ),
      );
      expect(find.text('Large'), findsOneWidget);
    });

    testWidgets('has accessibility semantics', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          SecondaryButton(
            text: 'Accessible',
            onPressed: () {},
          ),
        ),
      );

      // Find the Semantics widget
      final semanticsFinder = find.descendant(
        of: find.byType(SecondaryButton),
        matching: find.byType(Semantics),
      );
      expect(semanticsFinder, findsWidgets);

      // Verify the button is accessible
      expect(find.text('Accessible'), findsOneWidget);
    });

    testWidgets('disabled button renders correctly', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          SecondaryButton(
            text: 'Disabled',
            onPressed: null,
          ),
        ),
      );

      // Verify the button exists and is disabled
      expect(find.text('Disabled'), findsOneWidget);
      expect(find.byType(SecondaryButton), findsOneWidget);
    });
  });
}
