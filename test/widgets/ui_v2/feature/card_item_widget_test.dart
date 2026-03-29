// test/widgets/ui_v2/feature/card_item_widget_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/widgets/ui_v2/feature/card_item_widget.dart';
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

CardItem createTestCardItem({
  CardType? type,
  String? locationName,
  String? time,
  double? latitude,
  double? longitude,
}) {
  return CardItem(
    objectId: 'test-id',
    type: type ?? CardType.spot,
    locationName: locationName ?? 'Test Location',
    travelDate: DateTime.now(),
    time: time,
    latitude: latitude,
    longitude: longitude,
    sortOrder: 0,
    guideId: 'test-guide',
  );
}

void main() {
  group('CardItemWidget', () {
    testWidgets('renders card location name', (tester) async {
      final card = createTestCardItem(locationName: 'Tokyo Tower');

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(card: card),
        ),
      );

      expect(find.text('Tokyo Tower'), findsOneWidget);
    });

    testWidgets('shows time when available', (tester) async {
      final card = createTestCardItem(time: '10:00');

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(card: card),
        ),
      );

      expect(find.text('10:00'), findsOneWidget);
      expect(find.byIcon(Icons.access_time), findsOneWidget);
    });

    testWidgets('shows spot icon for spot type', (tester) async {
      final card = createTestCardItem(type: CardType.spot);

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(card: card),
        ),
      );

      expect(find.byIcon(Icons.place), findsOneWidget);
    });

    testWidgets('shows food icon for food type', (tester) async {
      final card = createTestCardItem(type: CardType.food);

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(card: card),
        ),
      );

      expect(find.byIcon(Icons.restaurant), findsOneWidget);
    });

    testWidgets('shows hotel icon for hotel type', (tester) async {
      final card = createTestCardItem(type: CardType.hotel);

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(card: card),
        ),
      );

      expect(find.byIcon(Icons.hotel), findsOneWidget);
    });

    testWidgets('shows transport icon for transport type', (tester) async {
      final card = createTestCardItem(type: CardType.transport);

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(card: card),
        ),
      );

      expect(find.byIcon(Icons.directions_car), findsOneWidget);
    });

    testWidgets('shows note icon for note type', (tester) async {
      final card = createTestCardItem(type: CardType.note);

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(card: card),
        ),
      );

      expect(find.byIcon(Icons.note), findsOneWidget);
    });

    testWidgets('calls onTap when tapped', (tester) async {
      final card = createTestCardItem();
      var tapped = false;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(
            card: card,
            onTap: () => tapped = true,
          ),
        ),
      );

      await tester.tap(find.byType(CardItemWidget));
      await tester.pumpAndSettle();

      expect(tapped, true);
    });

    testWidgets('shows edit button when onEdit provided', (tester) async {
      final card = createTestCardItem();

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(
            card: card,
            onEdit: () {},
          ),
        ),
      );

      expect(find.byIcon(Icons.edit), findsOneWidget);
    });

    testWidgets('shows delete button when onDelete provided', (tester) async {
      final card = createTestCardItem();

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(
            card: card,
            onDelete: () {},
          ),
        ),
      );

      expect(find.byIcon(Icons.close), findsOneWidget);
    });

    testWidgets('calls onEdit when edit button tapped', (tester) async {
      final card = createTestCardItem();
      var edited = false;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(
            card: card,
            onEdit: () => edited = true,
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.edit));
      await tester.pumpAndSettle();

      expect(edited, true);
    });

    testWidgets('calls onDelete when delete button tapped', (tester) async {
      final card = createTestCardItem();
      var deleted = false;

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(
            card: card,
            onDelete: () => deleted = true,
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(deleted, true);
    });

    testWidgets('has cream white background', (tester) async {
      final card = createTestCardItem();

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(card: card),
        ),
      );

      final container = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byType(CardItemWidget),
          matching: find.byType(AnimatedContainer),
        ).first,
      );

      final decoration = container.decoration as BoxDecoration;
      expect(decoration.color, DesignTokens.creamWhite);
    });

    testWidgets('renders without time', (tester) async {
      final card = createTestCardItem(time: null);

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(card: card),
        ),
      );

      expect(find.text('Test Location'), findsOneWidget);
      expect(find.byIcon(Icons.access_time), findsNothing);
    });

    testWidgets('truncates long location names', (tester) async {
      final card = createTestCardItem(
        locationName: 'This is a very long location name that should be truncated with ellipsis',
      );

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(card: card),
        ),
      );

      final text = tester.widget<Text>(find.textContaining('This is'));
      expect(text.maxLines, 1);
      expect(text.overflow, TextOverflow.ellipsis);
    });

    testWidgets('shows both edit and delete buttons when provided', (tester) async {
      final card = createTestCardItem();

      await tester.pumpWidget(
        wrapWithScreenUtil(
          CardItemWidget(
            card: card,
            onEdit: () {},
            onDelete: () {},
          ),
        ),
      );

      expect(find.byIcon(Icons.edit), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);
    });
  });
}