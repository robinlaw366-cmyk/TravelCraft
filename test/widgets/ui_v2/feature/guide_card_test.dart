// test/widgets/ui_v2/feature/guide_card_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/guide.dart';
import 'package:travelcraft/widgets/ui_v2/feature/guide_card.dart';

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

Guide createTestGuide({
  String? title,
  String? destination,
  int? days,
}) {
  final startDate = DateTime(2024, 3, 1);
  final endDate = days != null
      ? startDate.add(Duration(days: days - 1))
      : DateTime(2024, 3, 3);

  return Guide(
    objectId: 'test-id',
    title: title ?? 'Test Guide',
    destination: destination ?? 'Test Destination',
    startDate: startDate,
    endDate: endDate,
    ownerId: 'test-owner',
  );
}

void main() {
  group('GuideCard', () {
    testWidgets('renders front card with guide title', (tester) async {
      final guide = createTestGuide(title: 'Tokyo Adventure');

      await tester.pumpWidget(
        wrapWithScreenUtil(
          GuideCard(guide: guide),
        ),
      );

      expect(find.text('Tokyo Adventure'), findsOneWidget);
    });

    testWidgets('shows destination on front', (tester) async {
      final guide = createTestGuide(destination: 'Tokyo, Japan');

      await tester.pumpWidget(
        wrapWithScreenUtil(
          GuideCard(guide: guide),
        ),
      );

      expect(find.text('Tokyo, Japan'), findsOneWidget);
    });

    testWidgets('shows days badge', (tester) async {
      final guide = createTestGuide(days: 5);

      await tester.pumpWidget(
        wrapWithScreenUtil(
          GuideCard(guide: guide),
        ),
      );

      expect(find.text('5天'), findsOneWidget);
    });

    testWidgets('flips to back card on tap', (tester) async {
      final guide = createTestGuide();

      await tester.pumpWidget(
        wrapWithScreenUtil(
          GuideCard(guide: guide),
        ),
      );

      // Initially shows front
      expect(find.text('Test Guide'), findsOneWidget);

      // Tap to flip
      await tester.tap(find.byType(GuideCard));
      await tester.pumpAndSettle(Duration(seconds: 1));

      // Should show back card with stats
      expect(find.text('行程'), findsOneWidget);
      expect(find.text('地点'), findsOneWidget);
    });

    testWidgets('shows destination on back', (tester) async {
      final guide = createTestGuide();

      await tester.pumpWidget(
        wrapWithScreenUtil(
          GuideCard(guide: guide),
        ),
      );

      // Flip to back
      await tester.tap(find.byType(GuideCard));
      await tester.pumpAndSettle(Duration(seconds: 1));

      expect(find.text('Test Destination'), findsOneWidget);
    });

    testWidgets('shows card count on back when provided', (tester) async {
      final guide = createTestGuide();

      await tester.pumpWidget(
        wrapWithScreenUtil(
          GuideCard(
            guide: guide,
            cardCount: 5,
          ),
        ),
      );

      // Flip to back
      await tester.tap(find.byType(GuideCard));
      await tester.pumpAndSettle(Duration(seconds: 1));

      expect(find.text('5个'), findsOneWidget);
    });

    testWidgets('calls onTap on flip', (tester) async {
      final guide = createTestGuide();
      var tapped = false;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          GuideCard(
            guide: guide,
            onTap: () => tapped = true,
          ),
        ),
      );

      await tester.tap(find.byType(GuideCard));
      await tester.pumpAndSettle(Duration(seconds: 1));

      expect(tapped, true);
    });

    testWidgets('shows edit button when onEdit provided', (tester) async {
      final guide = createTestGuide();

      await tester.pumpWidget(
        wrapWithScreenUtil(
          GuideCard(
            guide: guide,
            onEdit: () {},
          ),
        ),
      );

      // Flip to back
      await tester.tap(find.byType(GuideCard));
      await tester.pumpAndSettle(Duration(seconds: 1));

      expect(find.byIcon(Icons.edit), findsOneWidget);
    });

    testWidgets('shows delete button when onDelete provided', (tester) async {
      final guide = createTestGuide();

      await tester.pumpWidget(
        wrapWithScreenUtil(
          GuideCard(
            guide: guide,
            onDelete: () {},
          ),
        ),
      );

      // Flip to back
      await tester.tap(find.byType(GuideCard));
      await tester.pumpAndSettle(Duration(seconds: 1));

      expect(find.byIcon(Icons.delete), findsOneWidget);
    });

    testWidgets('calls onEdit when edit button tapped', (tester) async {
      final guide = createTestGuide();
      var edited = false;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          GuideCard(
            guide: guide,
            onEdit: () => edited = true,
          ),
        ),
      );

      // Flip to back
      await tester.tap(find.byType(GuideCard));
      await tester.pumpAndSettle(Duration(seconds: 1));

      // Tap edit button
      await tester.tap(find.byIcon(Icons.edit));
      await tester.pumpAndSettle();

      expect(edited, true);
    });

    testWidgets('formats date range correctly', (tester) async {
      final guide = createTestGuide();

      await tester.pumpWidget(
        wrapWithScreenUtil(
          GuideCard(guide: guide),
        ),
      );

      // Should show formatted dates
      expect(find.textContaining('月'), findsOneWidget);
    });

    testWidgets('shows map placeholder on back', (tester) async {
      final guide = createTestGuide();

      await tester.pumpWidget(
        wrapWithScreenUtil(
          GuideCard(guide: guide),
        ),
      );

      // Flip to back
      await tester.tap(find.byType(GuideCard));
      await tester.pumpAndSettle(Duration(seconds: 1));

      expect(find.byIcon(Icons.map), findsOneWidget);
    });
  });
}