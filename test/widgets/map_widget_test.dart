// test/widgets/map_widget_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/widgets/map_widget.dart';
import 'package:travelcraft/widgets/ui/map_ambience_background.dart';

Widget wrapWithScreenUtil(Widget child) {
  return ScreenUtilInit(
    designSize: const Size(375, 812),
    minTextAdapt: true,
    child: MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 300,
          child: child,
        ),
      ),
    ),
  );
}

CardItem createTestCardWithLocation({
  String? id,
  CardType? type,
  String? locationName,
  double? latitude,
  double? longitude,
}) {
  return CardItem(
    objectId: id ?? 'test-id',
    type: type ?? CardType.spot,
    locationName: locationName ?? 'Test Location',
    travelDate: DateTime.now(),
    latitude: latitude,
    longitude: longitude,
    sortOrder: 0,
    guideId: 'test-guide',
  );
}

void main() {
  group('MapWidget', () {
    group('Placeholder', () {
      testWidgets('shows placeholder when no cards with location',
          (tester) async {
        // Cards without location
        final cards = [
          CardItem(
            objectId: '1',
            type: CardType.spot,
            locationName: 'No Location',
            travelDate: DateTime.now(),
            sortOrder: 0,
            guideId: 'test',
          ),
        ];

        await tester.pumpWidget(
          wrapWithScreenUtil(MapWidget(cards: cards)),
        );

        expect(find.text('暂无地图标记（站点还没有坐标）'), findsOneWidget);
        expect(find.byType(RouteMotif), findsOneWidget);
      });

      testWidgets('shows placeholder when cards list is empty', (tester) async {
        await tester.pumpWidget(
          wrapWithScreenUtil(const MapWidget(cards: [])),
        );

        expect(find.text('添加行程后，这里会显示地图'), findsOneWidget);
      });
    });

    group('CardItem location', () {
      test('hasLocation returns true when latitude and longitude are set', () {
        final card = createTestCardWithLocation(
          latitude: 35.6762,
          longitude: 139.6503,
        );

        expect(card.hasLocation, true);
      });

      test('hasLocation returns false when latitude is null', () {
        final card = createTestCardWithLocation(
          latitude: null,
          longitude: 139.6503,
        );

        expect(card.hasLocation, false);
      });

      test('hasLocation returns false when longitude is null', () {
        final card = createTestCardWithLocation(
          latitude: 35.6762,
          longitude: null,
        );

        expect(card.hasLocation, false);
      });

      test('hasLocation returns false when both are null', () {
        final card = createTestCardWithLocation(
          latitude: null,
          longitude: null,
        );

        expect(card.hasLocation, false);
      });
    });

    group('CardType displayName', () {
      test('spot displayName is 景点', () {
        expect(CardType.spot.displayName, '景点');
      });

      test('food displayName is 美食', () {
        expect(CardType.food.displayName, '美食');
      });

      test('hotel displayName is 住宿', () {
        expect(CardType.hotel.displayName, '住宿');
      });

      test('fromString 兼容旧数据 transport/note 转 spot', () {
        expect(CardType.fromString('transport'), CardType.spot);
        expect(CardType.fromString('note'), CardType.spot);
      });
    });
  });
}
