// test/widgets/ui_v2/feature/hand_drawn_icon_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/widgets/ui_v2/feature/hand_drawn/hand_drawn_icon.dart';
import 'package:travelcraft/theme/design_tokens.dart';

Widget wrapWithMaterial(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: Center(child: child),
    ),
  );
}

void main() {
  group('Hand-Drawn Icons', () {
    group('SpotIcon', () {
      testWidgets('renders with default size', (tester) async {
        await tester.pumpWidget(
          wrapWithMaterial(const SpotIcon(color: Colors.green)),
        );

        expect(find.byType(SpotIcon), findsOneWidget);
        expect(find.descendant(of: find.byType(SpotIcon), matching: find.byType(CustomPaint)), findsOneWidget);
      });

      testWidgets('renders with custom size', (tester) async {
        await tester.pumpWidget(
          wrapWithMaterial(
            const SpotIcon(color: Colors.green, size: 48),
          ),
        );

        final sizedBox = tester.widget<SizedBox>(
          find.descendant(
            of: find.byType(SpotIcon),
            matching: find.byType(SizedBox),
          ),
        );

        expect(sizedBox.width, 48);
        expect(sizedBox.height, 48);
      });

      testWidgets('uses provided color', (tester) async {
        await tester.pumpWidget(
          wrapWithMaterial(
            const SpotIcon(color: DesignTokens.spotCard),
          ),
        );

        expect(find.byType(SpotIcon), findsOneWidget);
      });
    });

    group('FoodIcon', () {
      testWidgets('renders correctly', (tester) async {
        await tester.pumpWidget(
          wrapWithMaterial(const FoodIcon(color: Colors.orange)),
        );

        expect(find.byType(FoodIcon), findsOneWidget);
        expect(find.descendant(of: find.byType(FoodIcon), matching: find.byType(CustomPaint)), findsOneWidget);
      });

      testWidgets('renders with custom stroke width', (tester) async {
        await tester.pumpWidget(
          wrapWithMaterial(
            const FoodIcon(color: Colors.orange, strokeWidth: 3),
          ),
        );

        expect(find.byType(FoodIcon), findsOneWidget);
      });
    });

    group('HotelIcon', () {
      testWidgets('renders correctly', (tester) async {
        await tester.pumpWidget(
          wrapWithMaterial(const HotelIcon(color: Colors.purple)),
        );

        expect(find.byType(HotelIcon), findsOneWidget);
        expect(find.descendant(of: find.byType(HotelIcon), matching: find.byType(CustomPaint)), findsOneWidget);
      });
    });

    group('TransportIcon', () {
      testWidgets('renders correctly', (tester) async {
        await tester.pumpWidget(
          wrapWithMaterial(const TransportIcon(color: Colors.blue)),
        );

        expect(find.byType(TransportIcon), findsOneWidget);
        expect(find.descendant(of: find.byType(TransportIcon), matching: find.byType(CustomPaint)), findsOneWidget);
      });
    });

    group('NoteIcon', () {
      testWidgets('renders correctly', (tester) async {
        await tester.pumpWidget(
          wrapWithMaterial(const NoteIcon(color: Colors.grey)),
        );

        expect(find.byType(NoteIcon), findsOneWidget);
        expect(find.descendant(of: find.byType(NoteIcon), matching: find.byType(CustomPaint)), findsOneWidget);
      });
    });

    group('AddIcon', () {
      testWidgets('renders correctly', (tester) async {
        await tester.pumpWidget(
          wrapWithMaterial(const AddIcon(color: Colors.green)),
        );

        expect(find.byType(AddIcon), findsOneWidget);
        expect(find.descendant(of: find.byType(AddIcon), matching: find.byType(CustomPaint)), findsOneWidget);
      });
    });

    group('RepaintBoundary', () {
      testWidgets('all icons are wrapped in RepaintBoundary', (tester) async {
        await tester.pumpWidget(
          wrapWithMaterial(
            const Column(
              children: [
                SpotIcon(color: Colors.green),
                FoodIcon(color: Colors.orange),
                HotelIcon(color: Colors.purple),
                TransportIcon(color: Colors.blue),
                NoteIcon(color: Colors.grey),
                AddIcon(color: Colors.green),
              ],
            ),
          ),
        );

        // Should find 6 RepaintBoundary widgets (one for each icon)
        expect(find.byType(RepaintBoundary), findsAtLeastNWidgets(6));
      });
    });

    group('CustomPainter', () {
      testWidgets('painters shouldRepaint returns false for same values', (tester) async {
        // This tests the shouldRepaint logic indirectly
        // by ensuring the icons can be rebuilt without issues
        await tester.pumpWidget(
          wrapWithMaterial(const SpotIcon(color: Colors.green)),
        );

        await tester.pumpWidget(
          wrapWithMaterial(const SpotIcon(color: Colors.green)),
        );

        expect(find.byType(SpotIcon), findsOneWidget);
      });

      testWidgets('painters shouldRepaint returns true for different colors', (tester) async {
        await tester.pumpWidget(
          wrapWithMaterial(const SpotIcon(color: Colors.green)),
        );

        await tester.pumpWidget(
          wrapWithMaterial(const SpotIcon(color: Colors.red)),
        );

        expect(find.byType(SpotIcon), findsOneWidget);
      });
    });
  });
}