// test/widgets/ui_v2/feature/guide_card_test.dart
import 'package:flutter/cupertino.dart' show CupertinoIcons;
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
    testWidgets('renders guide title', (tester) async {
      final guide = createTestGuide(title: 'Tokyo Adventure');

      await tester.pumpWidget(wrapWithScreenUtil(GuideCard(guide: guide)));
      await tester.pump();

      expect(find.text('Tokyo Adventure'), findsOneWidget);
    });

    testWidgets('shows destination', (tester) async {
      final guide = createTestGuide(destination: 'Tokyo, Japan');

      await tester.pumpWidget(wrapWithScreenUtil(GuideCard(guide: guide)));
      await tester.pump();

      expect(find.text('Tokyo, Japan'), findsOneWidget);
    });

    testWidgets('shows days badge', (tester) async {
      final guide = createTestGuide(days: 5);

      await tester.pumpWidget(wrapWithScreenUtil(GuideCard(guide: guide)));
      await tester.pump();

      expect(find.text('5天'), findsOneWidget);
    });

    testWidgets('shows card count badge when provided', (tester) async {
      final guide = createTestGuide();

      await tester.pumpWidget(
        wrapWithScreenUtil(GuideCard(guide: guide, cardCount: 5)),
      );
      await tester.pump();

      expect(find.text('5个地点'), findsOneWidget);
    });

    testWidgets('calls onTap when tapped', (tester) async {
      final guide = createTestGuide();
      var tapped = false;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          GuideCard(guide: guide, onTap: () => tapped = true),
        ),
      );
      await tester.pump();

      await tester.tap(find.byType(GuideCard));
      await tester.pump();

      expect(tapped, true);
    });

    testWidgets('formats date range correctly', (tester) async {
      final guide = createTestGuide();

      await tester.pumpWidget(wrapWithScreenUtil(GuideCard(guide: guide)));
      await tester.pump();

      expect(find.textContaining('月'), findsOneWidget);
    });

    testWidgets('shows map placeholder cover by default', (tester) async {
      final guide = createTestGuide();

      await tester.pumpWidget(wrapWithScreenUtil(GuideCard(guide: guide)));
      await tester.pump();

      expect(find.byIcon(CupertinoIcons.map_fill), findsOneWidget);
    });
  });
}
