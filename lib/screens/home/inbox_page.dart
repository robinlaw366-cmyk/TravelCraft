import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../../widgets/common/modern_loading.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../widgets/common/undo_snack_bar.dart';
import '../../utils/experience_rules.dart';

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
    final lines = splitFragmentLines(_controller.text);
    if (lines.isEmpty) {
      AppToast.show(context, message: '先写点什么再添加吧');
      return;
    }
    await _addLines(lines);
    _controller.clear();
  }

  /// 多行拆多条（规格第八节）：一次粘贴/输入多行自动拆开记。
  Future<void> _addLines(List<String> lines) async {
    List<Fragment> created;
    if (_injected) {
      final now = DateTime.now();
      created = [
        for (var i = 0; i < lines.length; i++)
          Fragment(
            id: 'frag-${const Uuid().v4()}',
            text: lines[i],
            createdAt: now.add(Duration(milliseconds: lines.length - i)),
          ),
      ];
    } else {
      created = await _store.addMany(lines);
    }
    if (!mounted || created.isEmpty) return;
    setState(() => _fragments.insertAll(0, created));
    AppToast.success(context,
        message: created.length == 1 ? '已记一条' : '已拆成 ${created.length} 条记下');
  }

  /// 剪贴板一键记：复制的地点/笔记直接进收件箱（多行自动拆）。
  Future<void> _addFromClipboard() async {
    String? text;
    try {
      text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    } catch (_) {
      if (mounted) AppToast.error(context, message: '读不到剪贴板，请手动粘贴');
      return;
    }
    final lines = splitFragmentLines(text ?? '');
    if (lines.isEmpty) {
      if (mounted) {
        AppToast.show(context, message: '剪贴板是空的，先复制想去的地方再来');
      }
      return;
    }
    await _addLines(lines);
  }

  /// 非危险删除立即生效 + 5 秒撤销，不弹窗（规格第八节）。
  Future<void> _remove(Fragment fragment) async {
    final snapshot = [..._fragments];
    setState(() => _fragments.removeWhere((f) => f.id == fragment.id));
    if (!_injected) await _store.remove(fragment.id);
    if (!mounted) return;
    showUndoSnackBar(
      context,
      message: '已删除这条碎片',
      onUndo: () async {
        if (mounted) setState(() => _fragments = snapshot);
        if (!_injected) await _store.replaceAll(snapshot);
      },
    );
  }

  /// 清空收件箱：清空保留确认，确认后仍可撤销恢复。
  Future<void> _clearAll() async {
    if (_fragments.isEmpty) return;
    final confirmed = await ConfirmDialog.show(
      context,
      title: '清空收件箱',
      content: '将删除全部 ${_fragments.length} 条碎片，清空后 5 秒内可撤销。',
      confirmText: '清空',
      confirmColor: context.tokens.error,
    );
    if (confirmed != true || !mounted) return;
    final snapshot = [..._fragments];
    setState(() => _fragments = []);
    if (!_injected) await _store.replaceAll(const []);
    if (!mounted) return;
    showUndoSnackBar(
      context,
      message: '收件箱已清空',
      onUndo: () async {
        if (mounted) setState(() => _fragments = snapshot);
        if (!_injected) await _store.replaceAll(snapshot);
      },
    );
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
    final guide =
        await _pickGuide(provider.guides, recommendation: recommendation);
    if (!mounted || guide == null) return;

    final guideId = guide.objectId;
    if (guideId == null || guideId.isEmpty) {
      AppToast.error(context, message: '这篇攻略还没保存好，稍后再试');
      return;
    }

    final ok = await _convertToGuide(provider, fragment, guide);
    if (!mounted) return;
    if (ok) {
      final title = guide.title.trim().isEmpty ? '攻略' : guide.title.trim();
      AppToast.success(context, message: '已转入「$title」');
    } else {
      AppToast.error(
        context,
        message: provider.errorMessage ?? '转入失败，请重试',
      );
    }
  }

  /// 单条转入核心（逐条与一键整理共用）：生成卡片成功后移除碎片。
  Future<bool> _convertToGuide(
      GuideProvider provider, Fragment fragment, Guide guide) async {
    final guideId = guide.objectId;
    if (guideId == null || guideId.isEmpty) return false;
    setState(() => _convertingIds.add(fragment.id));
    try {
      // addCard 依赖当前攻略上下文，先把详情加载进来。
      await provider.loadGuideDetail(guideId);
      if (!mounted) return false;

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
      if (ok) {
        // 转入成功静默移除（不走删除撤销条，避免批量整理时刷屏）。
        if (mounted) {
          setState(() => _fragments.removeWhere((f) => f.id == fragment.id));
        }
        if (!_injected) await _store.remove(fragment.id);
      }
      return ok;
    } finally {
      if (mounted) setState(() => _convertingIds.remove(fragment.id));
    }
  }

  /// 一键整理全部待处理：按推荐攻略分组，逐组勾选确认后批量转入
  /// （批量操作分组确认，不盲转；规格第八节）。
  Future<void> _organizeAll() async {
    if (_fragments.isEmpty) return;
    GuideProvider provider;
    try {
      provider = context.read<GuideProvider>();
    } on ProviderNotFoundException {
      AppToast.show(context, message: '还没有攻略，先创建一篇攻略吧');
      return;
    }
    if (provider.guides.isEmpty) {
      await provider.loadGuides();
      if (!mounted) return;
    }
    if (provider.guides.isEmpty) {
      AppToast.show(context, message: '还没有攻略，先创建一篇攻略吧');
      return;
    }
    // 分组：推荐攻略 -> 碎片列表（保序）。
    final groups = <String, ({Guide guide, List<Fragment> items})>{};
    for (final fragment in _fragments) {
      final rec = recommendGuide(fragment.text, provider.guides);
      final guide = rec?.guide ?? provider.guides.first;
      final key = guide.objectId ?? guide.title;
      groups
          .putIfAbsent(key, () => (guide: guide, items: []))
          .items
          .add(fragment);
    }
    final selectedKeys = groups.keys.toSet();
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: context.tokens.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(20.w, 4.h, 20.w, 4.h),
                child: Text('一键整理 ${_fragments.length} 条碎片',
                    style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        color: context.tokens.ink)),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 8.h),
                child: Text('已按推荐攻略分组，取消勾选的组不会转入',
                    style: TextStyle(
                        fontSize: 13.sp, color: context.tokens.inkSecondary)),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final entry in groups.entries)
                      CheckboxListTile(
                        value: selectedKeys.contains(entry.key),
                        onChanged: (v) => setSheetState(() {
                          if (v == true) {
                            selectedKeys.add(entry.key);
                          } else {
                            selectedKeys.remove(entry.key);
                          }
                        }),
                        title: Text(
                            '「${entry.value.guide.title.trim().isEmpty ? '未命名攻略' : entry.value.guide.title.trim()}」'
                            ' · ${entry.value.items.length} 条'),
                        subtitle: Text(
                          entry.value.items.map((f) => f.text).join('、'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 16.h),
                child: FilledButton(
                  onPressed: selectedKeys.isEmpty
                      ? null
                      : () => Navigator.pop(sheetContext, true),
                  style: FilledButton.styleFrom(
                    backgroundColor: context.tokens.buttonTintStrong,
                    foregroundColor: context.tokens.buttonForeground,
                    minimumSize: Size(double.infinity, 48.h),
                  ),
                  child: const Text('整理所选分组'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    var done = 0;
    var failed = 0;
    for (final entry in groups.entries) {
      if (!selectedKeys.contains(entry.key)) continue;
      for (final fragment in entry.value.items) {
        final ok = await _convertToGuide(provider, fragment, entry.value.guide);
        if (ok) {
          done++;
        } else {
          failed++;
        }
        if (!mounted) return;
      }
    }
    if (!mounted) return;
    AppToast.success(
      context,
      message:
          failed == 0 ? '已整理 $done 条碎片进攻略' : '整理了 $done 条，$failed 条没成功留在收件箱',
    );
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
                          ...guides.where((g) =>
                              g.objectId != recommendation.guide.objectId),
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
                        minLines: 1,
                        maxLines: 3,
                        textInputAction: TextInputAction.newline,
                        style: TextStyle(fontSize: 15.sp, color: tokens.ink),
                        decoration: InputDecoration(
                          hintText: '随手记：想去的店、刷到的景点…（多行自动拆条）',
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
                SizedBox(height: 10.h),
                Wrap(
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _addFromClipboard,
                      icon:
                          const Icon(CupertinoIcons.doc_on_clipboard, size: 16),
                      label: const Text('从剪贴板记一条'),
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44)),
                    ),
                    if (_fragments.isNotEmpty) ...[
                      FilledButton.icon(
                        onPressed: _organizeAll,
                        icon: const Icon(CupertinoIcons.tray_arrow_down,
                            size: 16),
                        label: Text('一键整理全部（${_fragments.length}）'),
                        style: FilledButton.styleFrom(
                          backgroundColor: tokens.buttonTintStrong,
                          foregroundColor: tokens.buttonForeground,
                          minimumSize: const Size(0, 44),
                        ),
                      ),
                      TextButton(
                        onPressed: _clearAll,
                        style: TextButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            foregroundColor: tokens.error),
                        child: const Text('清空'),
                      ),
                    ],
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
      return const AppSkeletonList(itemCount: 3);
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
              SizedBox(height: 20.h),
              FilledButton.icon(
                onPressed: _addFromClipboard,
                icon: const Icon(CupertinoIcons.doc_on_clipboard, size: 16),
                label: const Text('从剪贴板记一条'),
                style: FilledButton.styleFrom(
                  backgroundColor: tokens.buttonTintStrong,
                  foregroundColor: tokens.buttonForeground,
                  minimumSize: const Size(0, 44),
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
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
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
