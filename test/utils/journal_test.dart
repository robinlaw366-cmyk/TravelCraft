import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/models/guide.dart';
import 'package:travelcraft/utils/journal.dart';

Guide g(DateTime s, DateTime e) => Guide(
    objectId: 'g1',
    title: '大理三日',
    destination: '大理',
    startDate: s,
    endDate: e,
    ownerId: 'me');

void main() {
  test('phase auto-switch: pre/traveling/evening/post', () {
    final guide = g(DateTime(2026, 1, 10), DateTime(2026, 1, 12));
    expect(phaseFor(guide, DateTime(2026, 1, 1)), TripPhase.preTrip);
    expect(phaseFor(guide, DateTime(2026, 1, 11, 10)), TripPhase.traveling);
    expect(phaseFor(guide, DateTime(2026, 1, 11, 20)), TripPhase.evening);
    expect(phaseFor(guide, DateTime(2026, 1, 20)), TripPhase.postTrip);
  });

  test('journal auto-generated from real data, mishap stamped', () {
    final guide = g(DateTime(2026, 1, 10), DateTime(2026, 1, 12));
    final cards = [
      CardItem(
          type: CardType.spot,
          locationName: '洱海',
          travelDate: DateTime(2026, 1, 10),
          sortOrder: 0,
          guideId: 'g1',
          estimatedCost: 100),
    ];
    final pages = buildJournal(guide, cards, [
      Mishap(text: '在古城迷路绕三圈', at: DateTime(2026, 1, 10)),
    ]);
    expect(pages.first.kind, 'cover');
    expect(pages.any((p) => p.title == '迷路章'), isTrue);
    expect(pages.any((p) => p.kind == 'ticket'), isTrue);
    final share = journalShareText(guide, pages, desensitized: true);
    expect(share.contains('¥100'), isFalse);
    expect(share.contains('票根'), isFalse);
    final priv = journalShareText(guide, pages, desensitized: false);
    expect(priv.contains('票根'), isTrue);
  });

  test('focus guide prefers traveling over upcoming', () {
    final now = DateTime(2026, 1, 11, 10);
    final upcoming = g(DateTime(2026, 2, 1), DateTime(2026, 2, 3));
    final traveling = g(DateTime(2026, 1, 10), DateTime(2026, 1, 12));
    expect(focusGuide([upcoming, traveling], now), traveling);
  });
}
