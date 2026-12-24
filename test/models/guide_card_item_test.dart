import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/models/guide.dart';
import 'package:travelcraft/models/user_profile.dart';

void main() {
  group('Guide.fromMap', () {
    test('parses _id/_openid and numeric-ish fields without throwing', () {
      final guide = Guide.fromMap({
        '_id': 'g1',
        'title': '大理之旅',
        'destination': '大理',
        'startDate': '2026-05-01',
        'endDate': '2026-05-03',
        '_openid': 'user-1',
      });
      expect(guide.objectId, 'g1');
      expect(guide.ownerId, 'user-1');
      expect(guide.days, 3);
    });

    test('days never goes negative when end is before start', () {
      final guide = Guide(
        title: 't',
        destination: 'd',
        startDate: DateTime(2026, 5, 3),
        endDate: DateTime(2026, 5, 1),
        ownerId: 'u',
      );
      expect(guide.days, 1);
    });
  });

  group('CardItem.fromMap', () {
    test('accepts int coordinates and string numbers from backend JSON', () {
      final card = CardItem.fromMap({
        '_id': 'c1',
        'type': 'food',
        'locationName': '小吃街',
        'travelDate': '2026-05-01',
        'latitude': 39, // int, previously crashed `as double?`
        'longitude': '116.4',
        'sortOrder': 2.0,
        'guideId': 'g1',
        'nextTransport': 'walk',
        'nextTransportNotes': '',
        'transportDistance': '800',
        'transportDuration': 600.0,
      });
      expect(card.latitude, 39.0);
      expect(card.longitude, 116.4);
      expect(card.sortOrder, 2);
      expect(card.transportDistance, 800);
      expect(card.transportDuration, 600);
      expect(card.nextTransport, TransportType.walk);
      expect(card.nextTransportNotes, isNull);
      expect(card.hasLocation, isTrue);
    });

    test('unknown type/transport fall back safely', () {
      final card = CardItem.fromMap({
        'type': 'transport',
        'locationName': 'x',
        'travelDate': '2026-05-01',
        'sortOrder': 0,
        'guideId': 'g1',
        'nextTransport': 'flight',
      });
      expect(card.type, CardType.spot);
      expect(card.nextTransport, TransportType.walk);
    });
  });

  group('UserProfile.fromMap', () {
    test('parses _id', () {
      final profile = UserProfile.fromMap({
        '_id': 'p1',
        'userId': 'u1',
        'nickname': '旅人',
      });
      expect(profile.objectId, 'p1');
      expect(profile.nickname, '旅人');
    });
  });
}
