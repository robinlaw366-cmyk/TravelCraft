import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/card_item.dart';
import '../../models/guide.dart';
import '../../providers/guide_provider.dart';
import '../../services/fragment_store.dart';
import '../../theme/app_tokens.dart';
import '../../services/map_service.dart';
import '../../utils/alignment_rules.dart';
import '../../utils/paste_import.dart';
import '../../widgets/common/app_toast.dart';

/// 碎片收件箱：随手记下刷到的地点/灵感，之后一键转入某篇攻略生成卡片。
///
/// 转入时用 [extractPlaceDetails] 识别名称/时间/金额/类型（取首项），
/// 识别不到就用原文作名称、类型为景点；卡片落在攻略第一天、排在最后，
/// 之后可在攻略详情里调整日期与顺序。
class InboxPage extends StatefulWidget {
  /// 测试注入：非空时只用内存数据，不读写 [FragmentStore]。
  final List<Fragment>? initialFragments;

  const InboxPage({super.key, this.initialFragments});

  @override
  State<InboxPage> createState() => _InboxPageState();
}

class _InboxPageState extends State<InboxPage> {
  final FragmentStore _store = FragmentStore();
  final TextEditingController _controller = TextEditingController();

  List<Fragment> _fragments = [];
  bool _loading = true;

  /// 正在转入攻略的碎片 id，避免重复点击。
  final Set<String> _convertingIds = {};

  bool get _injected => widget.initialFragments != null;

  @override
  void initState() {
    super.initState();
    if (_injected) {
      _fragments = [...widget.initialFragments!];
      _loading = false;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final fragments = await _store.load();
    if (!mounted) return;
    setState(() {
      _fragments = fragments;
      _loading = false;
    });
  }

  Future<void> _add() async {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      AppToast.show(context, message: '先写点什么再添加吧');
      return;
    }
    Fragment? fragment;
    if (_injected) {
      fragment = Fragment(
        id: 'frag-${const Uuid().v4()}',
        text: text,
        createdAt: DateTime.now(),
      );
    } else {
      fragment = await _store.add(text);
    }
    if (!mounted) return;
    if (fragment == null) {
      AppToast.show(context, message: '先写点什么再添加吧');
      return;
    }
    setState(() => _fragments.insert(0, fragment!));
    _controller.clear();
  }

  Future<void> _remove(Fragment fragment) async {
    setState(() => _fragments.removeWhere((f) => f.id == fragment.id));
    if (!_injected) await _store.remove(fragment.id);
  }

  /// 选攻略 → 生成卡片 → 成功后碎片从收件箱移除。
  Future<void> _convert(Fragment fragment) async {
    if (_convertingIds.contains(fragment.id)) return;

    GuideProvider provider;
    try {
      provider = context.read<GuideProvider>();
    } on ProviderNotFoundException {
      AppToast.show(context, message: '还没有攻略，先创建一篇攻略吧');
      return;
    }

    // 攻略可能还没加载过（比如从别处直接进收件箱），空时先拉一次再判断。
    if (provider.guides.isEmpty) {
      await provider.loadGuides();
      if (!mounted) return;
    }
    if (provider.guides.isEmpty) {
      AppToast.show(context, message: '还没有攻略，先创建一篇攻略吧');
      return;
    }

    final recommendation = recommendGuide(fragment.text, provider.guides);
    final guide = await _pickGuide(provider.guides, recommendation: recommendation);
    if (!mounted || guide == null) return;

    final guideId = guide.objectId;
    if (guideId == null || guideId.isEmpty) {
      AppToast.error(context, message: '这篇攻略还没保存好，稍后再试');
      return;
    }

    setState(() => _convertingIds.add(fragment.id));
    try {
      // addCard 依赖当前攻略上下文，先把详情加载进来。
      await provider.loadGuideDetail(guideId);
      if (!mounted) return;

      final parsed = extractPlaceDetails(fragment.text).firstOrNull;
      final type = parsed?.type ?? CardType.spot;
      final name = parsed?.name ?? fragment.text;
      // 自动补坐标默认开（Nominatim 限频+缓存，失败保留纯名称）。
      double? lat;
      double? lng;
      try {
        final results = await PlaceSearchService.search(
            keywords: '$name ${guide.destination}', limit: 1);
        if (results.isNotEmpty) {
          final (gLat, gLng) = CoordinateConverter.wgs84ToGcj02(
              results.first.latitude, results.first.longitude);
          lat = gLat;
          lng = gLng;
        }
      } catch (_) {}
      final fill = fillEstimatedCost(type, parsed?.cost);
      final card = CardItem(
        type: type,
        locationName: name,
        travelDate: fragmentDate(fragment.text, guide),
        time: parsed?.time,
        latitude: lat,
        longitude: lng,
        sortOrder: 999,
        guideId: guideId,
        estimatedCost: fill.cost,
        estimatedCostAuto: fill.auto,
      );
      final ok = await provider.addCard(card);
      if (!mounted) return;
      if (ok) {
        await _remove(fragment);
        if (!mounted) return;
        final title = guide.title.trim().isEmpty ? '攻略' : guide.title.trim();
        AppToast.success(context, message: '已转入「$title」');
      } else {
        AppToast.error(
          context,
          message: provider.errorMessage ?? '转入失败，请重试',
        );
      }
    } finally {
      if (mounted) setState(() => _convertingIds.remove(fragment.id));
    }
  }

  Future<Guide?> _pickGuide(List<Guide> guides,
      {GuideRecommendation? recommendation}) {
    final tokens = context.tokens;
    return showModalBottomSheet<Guide>(
      context: context,
      showDragHandle: true,
      backgroundColor: tokens.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20.w, 4.h, 20.w, 8.h),
              child: Text(
                '转入哪篇攻略？',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                  color: tokens.ink,
                ),
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: guides.length,
                itemBuilder: (_, index) {
                  final ordered = recommendation == null
                      ? guides
                      : [
                          recommendation.guide,
                          ...guides.where(
                              (g) => g.objectId != recommendation.guide.objectId),
                        ];
                  final guide = ordered[index];
                  return ListTile(
                    leading: Icon(
                      CupertinoIcons.book,
                      color: tokens.primary,
                    ),
                    title: Text(
                      guide.title.trim().isEmpty ? '未命名攻略' : guide.title.trim(),
                      style: TextStyle(fontSize: 15.sp, color: tokens.ink),
                    ),
                    subtitle: Text(
                      recommendation?.guide.objectId == guide.objectId
                          ? '推荐 · ${recommendation!.reason} · ${_guideSubtitle(guide)}'
                          : _guideSubtitle(guide),
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: tokens.inkSecondary,
                      ),
                    ),
                    onTap: () => Navigator.of(sheetContext).pop(guide),
                  );
                },
              ),
            ),
            SizedBox(height: 8.h),
          ],
        ),
      ),
    );
  }

  String _guideSubtitle(Guide guide) {
    final start = guide.startDate;
    final date = '${start.month}月${start.day}日出发';
    final destination = guide.destination.trim();
    return destination.isEmpty ? date : '$destination · $date';
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(time.year, time.month, time.day);
    final hm =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
    if (day == today) return '今天 $hm';
    if (day == today.subtract(const Duration(days: 1))) return '昨天 $hm';
    if (time.year == now.year) return '${time.month}月${time.day}日 $hm';
    return '${time.year}年${time.month}月${time.day}日 $hm';
  }

  /// 识别预览：转入时会带上的时间/金额/类型，让用户心里有数。
  String? _parsedHint(Fragment fragment) {
    final parsed = extractPlaceDetails(fragment.text).firstOrNull;
    if (parsed == null) return null;
    final parts = <String>[];
    if (parsed.type != CardType.spot) parts.add(parsed.type.displayName);
    if (parsed.time != null) parts.add(parsed.time!);
    if (parsed.cost != null) {
      final cost = parsed.cost!;
      parts.add('¥${cost.toStringAsFixed(cost % 1 == 0 ? 0 : 2)}');
    }
    return parts.isEmpty ? null : parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Scaffold(
      backgroundColor: tokens.background,
      appBar: AppBar(
        title: const Text('碎片收件箱'),
        backgroundColor: tokens.background,
        foregroundColor: tokens.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 12.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '刷到想去的地方先随手记在这里，之后一键转入攻略。',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: tokens.inkSecondary,
                  ),
                ),
                SizedBox(height: 12.h),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _add(),
                        style: TextStyle(fontSize: 15.sp, color: tokens.ink),
                        decoration: InputDecoration(
                          hintText: '随手记：想去的店、刷到的景点…',
                          hintStyle: TextStyle(
                            fontSize: 14.sp,
                            color: tokens.inkHint,
                          ),
                          filled: true,
                          fillColor: tokens.card,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 14.w,
                            vertical: 14.h,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md.r),
                            borderSide: BorderSide(color: tokens.outlineSoft),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md.r),
                            borderSide: BorderSide(color: tokens.outlineSoft),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md.r),
                            borderSide: BorderSide(color: tokens.primary),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    FilledButton(
                      onPressed: _add,
                      style: FilledButton.styleFrom(
                        backgroundColor: tokens.buttonTintStrong,
                        foregroundColor: tokens.buttonForeground,
                        minimumSize: Size(72.w, 50.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md.r),
                        ),
                      ),
                      child: Text(
                        '添加',
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(child: _buildBody(tokens)),
        ],
      ),
    );
  }

  Widget _buildBody(AppTokens tokens) {
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(color: tokens.primary),
      );
    }
    if (_fragments.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 40.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72.r,
                height: 72.r,
                decoration: BoxDecoration(
                  color: tokens.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  CupertinoIcons.tray,
                  size: 34.sp,
                  color: tokens.primary,
                ),
              ),
              SizedBox(height: 16.h),
              Text(
                '收件箱是空的',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                  color: tokens.ink,
                ),
              ),
              SizedBox(height: 8.h),
              Text(
                '看到想去的餐厅、景点或是朋友推荐的好去处，\n先记一笔在这里，出发前再整理进攻略。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.sp,
                  height: 1.5,
                  color: tokens.inkSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 32.h),
      itemCount: _fragments.length,
      separatorBuilder: (context, index) => SizedBox(height: 12.h),
      itemBuilder: (_, index) => _fragmentCard(tokens, _fragments[index]),
    );
  }

  Widget _fragmentCard(AppTokens tokens, Fragment fragment) {
    final converting = _convertingIds.contains(fragment.id);
    final hint = _parsedHint(fragment);
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 8.w, 8.h),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(AppRadius.card.r),
        border: Border.all(color: tokens.outlineSoft),
        boxShadow: tokens.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(right: 8.w),
            child: Text(
              fragment.text,
              style: TextStyle(
                fontSize: 15.sp,
                height: 1.45,
                color: tokens.ink,
              ),
            ),
          ),
          if (hint != null) ...[
            SizedBox(height: 6.h),
            Text(
              hint,
              style: TextStyle(fontSize: 12.sp, color: tokens.primary),
            ),
          ],
          SizedBox(height: 4.h),
          Row(
            children: [
              Text(
                _formatTime(fragment.createdAt),
                style: TextStyle(
                  fontSize: 12.sp,
                  color: tokens.inkSecondary,
                ),
              ),
              const Spacer(),
              if (converting)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  child: SizedBox(
                    width: 18.r,
                    height: 18.r,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: tokens.primary,
                    ),
                  ),
                )
              else
                TextButton.icon(
                  onPressed: () => _convert(fragment),
                  icon: Icon(CupertinoIcons.tray_arrow_down, size: 18.sp),
                  label: const Text('转入攻略'),
                  style: TextButton.styleFrom(
                    foregroundColor: tokens.primary,
                  ),
                ),
              IconButton(
                onPressed: converting ? null : () => _remove(fragment),
                icon: const Icon(CupertinoIcons.trash),
                iconSize: 20.sp,
                color: tokens.inkSecondary,
                tooltip: '删除',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
