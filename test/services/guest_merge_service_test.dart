import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/models/guide.dart';
import 'package:travelcraft/services/guest_merge_service.dart';
import 'package:travelcraft/services/local_guide_store.dart';

/// 假云端上传：标题含「失败」的攻略抛错，其余成功。
class _FakeUploader implements CloudGuideUploader {
  final List<String> uploadedTitles = [];

  @override
  Future<Guide?> uploadGuide(Guide guide, List<CardItem> cards) async {
    if (guide.title.contains('失败')) {
      throw Exception('network down');
    }
    uploadedTitles.add(guide.title);
    return guide.copyWith(objectId: 'cloud-${guide.objectId}');
  }
}

Guide _localGuide(String title) => Guide(
      title: title,
      destination: '大理',
      startDate: DateTime(2026, 5, 1),
      endDate: DateTime(2026, 5, 3),
      ownerId: 'local-guest',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('逐份上传：成功标记、失败保留可重试、不重复上传', () async {
    final store = LocalGuideStore();
    final ok = await store.createGuide(_localGuide('大理慢旅行'));
    await store.createGuide(_localGuide('会失败的攻略'));
    await store.createCard(CardItem(
      type: CardType.spot,
      locationName: '洱海生态廊道',
      travelDate: DateTime(2026, 5, 1),
      time: '09:00',
      sortOrder: 0,
      guideId: ok.objectId!,
    ));

    final uploader = _FakeUploader();
    final service = GuestMergeService(localStore: store, uploader: uploader);

    expect(await service.pendingCount(), 2);

    final first = await service.mergePending();
    expect(first.succeeded, 1);
    expect(first.failed, 1);
    expect(first.failedTitles, ['会失败的攻略']);
    // 本地副本保留，不删用户数据
    expect((await store.loadGuides()).length, 2);
    // 失败的仍待同步，成功的已标记
    expect(await service.pendingCount(), 1);

    // 重试只上传失败的那份，不重复上传已成功的
    final second = await service.mergePending();
    expect(second.succeeded, 0);
    expect(second.failed, 1);
    expect(uploader.uploadedTitles, ['大理慢旅行']);
  });

  test('没有待同步攻略时合并为空操作', () async {
    final service = GuestMergeService(
      localStore: LocalGuideStore(),
      uploader: _FakeUploader(),
    );
    expect(await service.pendingCount(), 0);
    final result = await service.mergePending();
    expect(result.allSucceeded, isTrue);
    expect(result.succeeded, 0);
  });

  test('打勾状态持久化往返', () async {
    final store = LocalGuideStore();
    await store.saveCheckedStops('g1', {'c1', 'c2'});
    expect(await store.loadCheckedStops('g1'), {'c1', 'c2'});
    expect(await store.loadCheckedStops('不存在'), isEmpty);
  });
}
