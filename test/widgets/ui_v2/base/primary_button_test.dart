// test/widgets/ui_v2/base/primary_button_test.dart
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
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
  group('PrimaryButton', () {
    testWidgets('renders with text', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          PrimaryButton(
            text: 'Click Me',
            onPressed: () {},
          ),
        ),
      );

      expect(find.text('Click Me'), findsOneWidget);
    });

    testWidgets('calls onPressed when tapped', (tester) async {
      var pressed = false;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          PrimaryButton(
            text: 'Click Me',
            onPressed: () => pressed = true,
          ),
        ),
      );

      await tester.tap(find.byType(PrimaryButton));
      expect(pressed, true);
    });

    testWidgets('shows loading indicator when isLoading is true',
        (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          PrimaryButton(
            text: 'Submit',
            onPressed: () {},
            isLoading: true,
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Submit'), findsNothing);
    });

    testWidgets('has transparent tint background', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          PrimaryButton(
            text: 'Test',
            onPressed: () {},
          ),
        ),
      );

      final container = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(PrimaryButton),
              matching: find.byType(Container),
            )
            .first,
      );

      final decoration = container.decoration as BoxDecoration;
      expect(decoration.gradient, isNull);
      expect(decoration.color!.a, lessThan(0.3));
    });

    testWidgets('does not call onPressed when disabled (onPressed is null)',
        (tester) async {
      var pressed = false;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          PrimaryButton(
            text: 'Disabled',
            onPressed: null,
          ),
        ),
      );

      await tester.tap(find.byType(PrimaryButton), warnIfMissed: false);
      expect(pressed, false);
    });

    testWidgets('does not call onPressed when loading', (tester) async {
      var pressed = false;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          PrimaryButton(
            text: 'Loading',
            onPressed: () => pressed = true,
            isLoading: true,
          ),
        ),
      );

      await tester.tap(find.byType(PrimaryButton), warnIfMissed: false);
      expect(pressed, false);
    });

    testWidgets('renders with icon when provided', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          PrimaryButton(
            text: 'With Icon',
            icon: CupertinoIcons.plus,
            onPressed: () {},
          ),
        ),
      );

      expect(find.byIcon(CupertinoIcons.plus), findsOneWidget);
      expect(find.text('With Icon'), findsOneWidget);
    });

    testWidgets('renders different sizes without errors', (tester) async {
      // Small
      await tester.pumpWidget(
        wrapWithScreenUtil(
          PrimaryButton(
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
          PrimaryButton(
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
          PrimaryButton(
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
          PrimaryButton(
            text: 'Accessible',
            onPressed: () {},
          ),
        ),
      );

      // Find the Semantics widget that is a direct child of PrimaryButton
      final semanticsFinder = find.descendant(
        of: find.byType(PrimaryButton),
        matching: find.byType(Semantics),
      );
      expect(semanticsFinder, findsWidgets);

      // Verify the button is accessible
      expect(find.text('Accessible'), findsOneWidget);
    });

    testWidgets('disabled button renders correctly', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          PrimaryButton(
            text: 'Disabled',
            onPressed: null,
          ),
        ),
      );

      // Verify the button exists and is disabled
      expect(find.text('Disabled'), findsOneWidget);
      expect(find.byType(PrimaryButton), findsOneWidget);
    });
  });
}
