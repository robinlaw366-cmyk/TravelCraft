import '../models/card_item.dart';
import '../models/guide.dart';
import 'card_service.dart';
import 'guide_service.dart';
import 'local_guide_store.dart';

/// 游客数据上云合并：用户确认后才逐份上传，绝不静默合并。
///
/// 逻辑抽层：上传动作通过 [CloudGuideUploader] 注入，
/// 无云端环境时可用假实现单测；生产实现复用现有云端创建接口。

abstract class CloudGuideUploader {
  /// 上传一份攻略及其卡片，成功返回云端攻略，失败返回 null 或抛错。
  Future<Guide?> uploadGuide(Guide guide, List<CardItem> cards);
}

/// 生产实现：复用 GuideService/CardService 现有创建接口。
class ServiceCloudGuideUploader implements CloudGuideUploader {
  final GuideService _guideService;
  final CardService _cardService;

  ServiceCloudGuideUploader(
      {GuideService? guideService, CardService? cardService})
      : _guideService = guideService ?? GuideService(),
        _cardService = cardService ?? CardService();

  @override
  Future<Guide?> uploadGuide(Guide guide, List<CardItem> cards) async {
    // 去掉本地 id/owner，让云端生成新 id 并绑定当前用户。
    final cloudGuide = Guide(
      title: guide.title,
      destination: guide.destination,
      startDate: guide.startDate,
      endDate: guide.endDate,
      ownerId: '',
      coverImageUrl: guide.coverImageUrl,
      coverPresetId: guide.coverPresetId,
      totalBudget: guide.totalBudget,
    );
    final created = await _guideService.createGuide(cloudGuide);
    if (created?.objectId == null) return null;
    if (cards.isNotEmpty) {
      final cloudCards = cards
          .map((c) => CardItem(
                type: c.type,
                locationName: c.locationName,
                travelDate: c.travelDate,
                time: c.time,
                latitude: c.latitude,
                longitude: c.longitude,
                sortOrder: c.sortOrder,
                guideId: created!.objectId!,
                nextTransport: c.nextTransport,
                nextTransportNotes: c.nextTransportNotes,
                transportDistance: c.transportDistance,
                transportDuration: c.transportDuration,
                estimatedCost: c.estimatedCost,
              ))
          .toList();
      await _cardService.createCards(cloudCards);
    }
    return created;
  }
}

class GuestMergeResult {
  final int succeeded;
  final int failed;

  /// 失败保留在本地的攻略标题（可重试）。
  final List<String> failedTitles;

  const GuestMergeResult({
    required this.succeeded,
    required this.failed,
    required this.failedTitles,
  });

  bool get allSucceeded => failed == 0;
}

class GuestMergeService {
  final LocalGuideStore _localStore;
  final CloudGuideUploader _uploader;

  GuestMergeService({
    LocalGuideStore? localStore,
    CloudGuideUploader? uploader,
  })  : _localStore = localStore ?? LocalGuideStore(),
        _uploader = uploader ?? ServiceCloudGuideUploader();

  /// 待同步的本地攻略数（登录后提示用）。
  Future<int> pendingCount() async =>
      (await _localStore.loadUnsyncedLocalGuides()).length;

  /// 逐份上传待同步攻略。成功的标记已同步（本地副本保留，不删用户数据）；
  /// 失败的保留未标记状态，可再次调用重试。单份失败不中断其余。
  Future<GuestMergeResult> mergePending() async {
    final pending = await _localStore.loadUnsyncedLocalGuides();
    var succeeded = 0;
    final failedTitles = <String>[];
    for (final guide in pending) {
      try {
        final cards = await _localStore.loadCards(guide.objectId!);
        final uploaded = await _uploader.uploadGuide(guide, cards);
        if (uploaded?.objectId != null) {
          await _localStore.markLocalGuideSynced(guide.objectId!);
          succeeded++;
        } else {
          failedTitles.add(guide.title);
        }
      } catch (_) {
        failedTitles.add(guide.title);
      }
    }
    return GuestMergeResult(
      succeeded: succeeded,
      failed: failedTitles.length,
      failedTitles: failedTitles,
    );
  }
}
