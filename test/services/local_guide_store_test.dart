import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/models/guide.dart';
import 'package:travelcraft/services/local_guide_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('本地攻略 CRUD 与卡片联动删除', () async {
    final store = LocalGuideStore();
    final created = await store.createGuide(Guide(
      title: '本地行程',
      destination: '大理',
      startDate: DateTime(2026, 5, 1),
      endDate: DateTime(2026, 5, 3),
      ownerId: '',
    ));
    expect(created.objectId, startsWith('local-'));
    expect((await store.loadGuides()).single.title, '本地行程');

    final card = await store.createCard(CardItem(
      type: CardType.spot,
      locationName: '洱海',
      travelDate: DateTime(2026, 5, 1),
      latitude: 25.6,
      longitude: 100.2,
      sortOrder: 0,
      guideId: created.objectId!,
    ));
    expect(card.objectId, startsWith('local-'));
    expect((await store.loadCards(created.objectId!)).single.locationName, '洱海');

    await store.updateGuide(created.copyWith(title: '改名了'));
    expect((await store.getGuideById(created.objectId!))!.title, '改名了');

    await store.deleteGuide(created.objectId!);
    expect(await store.loadGuides(), isEmpty);
    expect(await store.loadCards(created.objectId!), isEmpty);
  });

  test('每晚三句话存取（补齐 3 句）', () async {
    final store = LocalGuideStore();
    expect(await store.loadNightlyNote('g1'), ['', '', '']);
    await store.saveNightlyNote('g1', ['开心', '好吃']);
    expect(await store.loadNightlyNote('g1'), ['开心', '好吃', '']);
  });
}
