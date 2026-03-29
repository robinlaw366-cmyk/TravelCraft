// test/widgets/ui_v2/feature/winding_timeline_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/widgets/ui_v2/feature/winding_timeline/winding_timeline.dart';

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

CardItem createTestCard({
  String? id,
  CardType? type,
  String? locationName,
  String? time,
  int sortOrder = 0,
}) {
  return CardItem(
    objectId: id ?? 'test-id-$sortOrder',
    type: type ?? CardType.spot,
    locationName: locationName ?? 'Test Location $sortOrder',
    travelDate: DateTime.now(),
    time: time,
    sortOrder: sortOrder,
    guideId: 'test-guide',
  );
}

void main() {
  group('WindingTimeline', () {
    testWidgets('renders empty state when no cards', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          const WindingTimeline(cards: []),
        ),
      );

      expect(find.text('暂无行程安排'), findsOneWidget);
      expect(find.byIcon(Icons.event_note_outlined), findsOneWidget);
    });

    testWidgets('renders single card', (tester) async {
      final cards = [createTestCard(locationName: 'Tokyo Tower')];

      await tester.pumpWidget(
        wrapWithScreenUtil(
          WindingTimeline(cards: cards),
        ),
      );

      // Wait for animations
      await tester.pumpAndSettle();

      expect(find.text('Tokyo Tower'), findsOneWidget);
    });

    testWidgets('renders multiple cards sorted by sortOrder', (tester) async {
      final cards = [
        createTestCard(id: '1', locationName: 'First', sortOrder: 0),
        createTestCard(id: '2', locationName: 'Second', sortOrder: 1),
        createTestCard(id: '3', locationName: 'Third', sortOrder: 2),
      ];

      await tester.pumpWidget(
        wrapWithScreenUtil(
          WindingTimeline(cards: cards),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsOneWidget);
      expect(find.text('Third'), findsOneWidget);
    });

    testWidgets('shows time when available', (tester) async {
      final cards = [createTestCard(time: '10:00')];

      await tester.pumpWidget(
        wrapWithScreenUtil(
          WindingTimeline(cards: cards),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('10:00'), findsOneWidget);
    });

    testWidgets('shows type label', (tester) async {
      final cards = [createTestCard(type: CardType.food)];

      await tester.pumpWidget(
        wrapWithScreenUtil(
          WindingTimeline(cards: cards),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('美食'), findsOneWidget);
    });

    testWidgets('calls onCardTap when card is tapped', (tester) async {
      final cards = [createTestCard(locationName: 'Test')];
      CardItem? tappedCard;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          WindingTimeline(
            cards: cards,
            onCardTap: (card) => tappedCard = card,
          ),
        ),
      );

      await tester.pumpAndSettle();

      await tester.tap(find.text('Test'));
      await tester.pumpAndSettle();

      expect(tappedCard, isNotNull);
      expect(tappedCard!.locationName, 'Test');
    });

    testWidgets('uses custom cardBuilder when provided', (tester) async {
      final cards = [createTestCard(locationName: 'Original')];

      await tester.pumpWidget(
        wrapWithScreenUtil(
          WindingTimeline(
            cards: cards,
            cardBuilder: (card, index) => Text('Custom: ${card.locationName}'),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Custom: Original'), findsOneWidget);
      expect(find.text('Original'), findsNothing);
    });

    testWidgets('renders all card types', (tester) async {
      final cards = [
        createTestCard(type: CardType.spot, locationName: '景点'),
        createTestCard(type: CardType.food, locationName: '美食'),
        createTestCard(type: CardType.hotel, locationName: '住宿'),
        createTestCard(type: CardType.transport, locationName: '交通'),
        createTestCard(type: CardType.note, locationName: '笔记'),
      ];

      await tester.pumpWidget(
        wrapWithScreenUtil(
          WindingTimeline(cards: cards),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('景点'), findsOneWidget);
      expect(find.text('美食'), findsOneWidget);
      expect(find.text('住宿'), findsOneWidget);
      expect(find.text('交通'), findsOneWidget);
      expect(find.text('笔记'), findsOneWidget);
    });

    testWidgets('supports shrinkWrap mode', (tester) async {
      final cards = [
        createTestCard(locationName: 'Card 1'),
        createTestCard(locationName: 'Card 2'),
      ];

      await tester.pumpWidget(
        wrapWithScreenUtil(
          SingleChildScrollView(
            child: WindingTimeline(
              cards: cards,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Card 1'), findsOneWidget);
      expect(find.text('Card 2'), findsOneWidget);
    });
  });
}