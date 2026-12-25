// test/widgets/ui_v2/feature/winding_timeline_test.dart
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/widgets/ui_v2/feature/hand_drawn/hand_drawn_icon.dart';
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
  setUp(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.physicalSize = const Size(375, 812);
    view.devicePixelRatio = 1.0;
  });

  group('WindingTimeline', () {
    testWidgets('renders empty state when no cards', (tester) async {
      await tester.pumpWidget(
        wrapWithScreenUtil(
          const WindingTimeline(cards: []),
        ),
      );

      expect(find.text('暂无行程安排'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.calendar), findsOneWidget);
    });

    testWidgets('renders single card', (tester) async {
      final cards = [createTestCard(locationName: 'Tokyo Tower')];

      await tester.pumpWidget(
        wrapWithScreenUtil(
          WindingTimeline(cards: cards),
        ),
      );

      // Wait for animations
      await tester.pump(const Duration(seconds: 1));

      expect(find.textContaining('Tokyo Tower'), findsOneWidget);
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

      await tester.pump(const Duration(seconds: 1));

      expect(find.textContaining('First'), findsOneWidget);
      expect(find.textContaining('Second'), findsOneWidget);
      expect(find.textContaining('Third'), findsOneWidget);
    });

    testWidgets('shows time when available', (tester) async {
      final cards = [createTestCard(time: '10:00')];

      await tester.pumpWidget(
        wrapWithScreenUtil(
          WindingTimeline(cards: cards),
        ),
      );

      await tester.pump(const Duration(seconds: 1));

      expect(find.textContaining('10:00'), findsOneWidget);
    });

    testWidgets('shows type icon', (tester) async {
      final cards = [createTestCard(type: CardType.food)];

      await tester.pumpWidget(
        wrapWithScreenUtil(
          WindingTimeline(cards: cards),
        ),
      );

      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(FoodIcon), findsWidgets);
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

      await tester.pump(const Duration(seconds: 1));

      await tester.tap(find.textContaining('Test'));
      await tester.pump(const Duration(seconds: 1));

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

      await tester.pump(const Duration(seconds: 1));

      expect(find.text('Custom: Original'), findsOneWidget);
      expect(find.text('Original'), findsNothing);
    });

    testWidgets('renders all card types', (tester) async {
      final cards = [
        createTestCard(type: CardType.spot, locationName: '景点'),
        createTestCard(type: CardType.food, locationName: '美食'),
        createTestCard(type: CardType.hotel, locationName: '住宿'),
        createTestCard(type: CardType.spot, locationName: '车站'),
        createTestCard(type: CardType.food, locationName: '备注点'),
      ];

      await tester.pumpWidget(
        wrapWithScreenUtil(
          WindingTimeline(cards: cards),
        ),
      );

      await tester.pump(const Duration(seconds: 1));

      expect(find.textContaining('景点'), findsOneWidget);
      expect(find.textContaining('美食'), findsOneWidget);
      expect(find.textContaining('住宿'), findsOneWidget);
      expect(find.textContaining('车站'), findsOneWidget);
      expect(find.textContaining('备注点'), findsOneWidget);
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

      await tester.pump(const Duration(seconds: 1));

      expect(find.textContaining('Card 1'), findsOneWidget);
      expect(find.textContaining('Card 2'), findsOneWidget);
    });
  });
}
