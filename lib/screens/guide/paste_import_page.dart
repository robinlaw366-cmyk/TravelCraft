import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/card_item.dart';
import '../../models/guide.dart';
import '../../providers/auth_provider.dart';
import '../../providers/guide_provider.dart';
import '../../services/map_service.dart';
import '../../theme/design_tokens.dart';
import '../../utils/alignment_rules.dart';
import '../../utils/paste_import.dart';
import '../../utils/budget.dart';
import '../../widgets/common/app_toast.dart';
import '../../theme/app_tokens.dart';

/// 粘贴导入：把攻略笔记/聊天记录粘贴进来，抽取候选地点，
/// 勾选确认后生成攻略与卡片。可选逐个补坐标（Nominatim，
/// 遵守 ≥1100ms 间隔与缓存；失败保留纯名称卡片）。
class PasteImportPage extends StatefulWidget {
  /// 预填文本（分享进入/截图 harness 用），非空时自动抽取一次。
  final String? initialText;

  /// 详情页入口：导入到已有攻略（双入口规格），为空则新建攻略。
  final Guide? targetGuide;

  const PasteImportPage({super.key, this.initialText, this.targetGuide});

  @override
  State<PasteImportPage> createState() => _PasteImportPageState();
}

class _PasteImportPageState extends State<PasteImportPage> {
  final _textController = TextEditingController();
  final _titleController = TextEditingController(text: '粘贴导入的行程');
  final _destinationController = TextEditingController();

  List<ParsedPlace> _candidates = [];
  final Set<String> _selected = {};
  bool _extracted = false;
  bool _geocode = true; // 自动补坐标默认开（对齐规格）
  bool _creating = false;
  String? _progress;
  late DateTime _startDate;

  /// 由 DayX 标记推出的天数（新建攻略时结束日=首日+天数-1）。
  int _days = 1;
  // 预填 dirty 标记：用户手改标题/目的地后，重新抽取不再覆盖。
  bool _titleDirty = false;
  bool _destinationDirty = false;

  DateTime get _endDate => _startDate.add(Duration(days: _days - 1));

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate =
        DateTime(now.year, now.month, now.day).add(const Duration(days: 7));
    if (widget.initialText != null && widget.initialText!.isNotEmpty) {
      _textController.text = widget.initialText!;
      _candidates = extractPlaceDetails(widget.initialText!);
      _selected.addAll(_candidates.map((c) => c.name));
      _extracted = true;
      _applyMeta(widget.initialText!);
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    _titleController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  /// 机器预填标题/目的地/天数：手改过的不覆盖（规格第八节）。
  void _applyMeta(String text) {
    final meta = inferPasteMeta(text);
    if (!_titleDirty && meta.title != null) {
      _titleController.text = meta.title!;
    }
    if (!_destinationDirty && meta.destination != null) {
      _destinationController.text = meta.destination!;
    }
    if (meta.days != null && meta.days! > 1) _days = meta.days!;
  }

  void _extract() {
    final found = extractPlaceDetails(_textController.text);
    setState(() {
      _candidates = found;
      _selected
        ..clear()
        ..addAll(found.map((c) => c.name));
      _extracted = true;
      _applyMeta(_textController.text);
    });
    if (found.isEmpty) {
      AppToast.show(context, message: '没抽到地点，试试一行一个地点名');
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked != null) setState(() => _startDate = picked);
  }

  Future<void> _create() async {
    final places =
        _candidates.where((c) => _selected.contains(c.name)).toList();
    final names = places.map((c) => c.name).toList();
    if (names.isEmpty) {
      AppToast.show(context, message: '至少勾选一个地点');
      return;
    }
    setState(() {
      _creating = true;
      _progress = '正在创建攻略…';
    });

    final provider = context.read<GuideProvider>();
    final auth = context.read<AuthProvider>();
    final destination = _destinationController.text.trim();
    if (widget.targetGuide?.objectId != null) {
      await _importIntoExisting(provider, places, destination);
      return;
    }
    final guide = Guide(
      title: _titleController.text.trim().isEmpty
          ? '粘贴导入的行程'
          : _titleController.text.trim(),
      destination: destination.isEmpty ? names.first : destination,
      startDate: _startDate,
      endDate: _endDate,
      ownerId: auth.userId ?? 'local-guest',
    );
    final created = await provider.createGuide(guide);
    if (!mounted) return;
    if (created == null || created.objectId == null) {
      setState(() {
        _creating = false;
        _progress = null;
      });
      AppToast.error(context, message: provider.errorMessage ?? '创建失败，请重试');
      return;
    }

    final cards = <CardItem>[];
    for (var i = 0; i < names.length; i++) {
      double? lat;
      double? lng;
      if (_geocode) {
        if (mounted) {
          setState(
              () => _progress = '正在补坐标 ${i + 1}/${names.length}：${names[i]}');
        }
        try {
          final query =
              destination.isEmpty ? names[i] : '${names[i]} $destination';
          final results =
              await PlaceSearchService.search(keywords: query, limit: 1);
          if (results.isNotEmpty) {
            // Nominatim 返回 WGS-84，存储格式是 GCJ-02，边界转换。
            final (gLat, gLng) = CoordinateConverter.wgs84ToGcj02(
              results.first.latitude,
              results.first.longitude,
            );
            lat = gLat;
            lng = gLng;
          }
        } catch (_) {
          // 补坐标失败保留纯名称卡片，不阻断导入。
        }
      }
      cards.add(CardItem(
        type: places[i].type,
        locationName: names[i],
        // DayX 分日落位，相对首日钳制到攻略范围。
        travelDate:
            importDateForOffset(_startDate, _endDate, places[i].dayOffset),
        time: places[i].time,
        latitude: lat,
        longitude: lng,
        sortOrder: i,
        guideId: created.objectId!,
        estimatedCost: fillEstimatedCost(places[i].type, places[i].cost).cost,
        estimatedCostAuto:
            fillEstimatedCost(places[i].type, places[i].cost).auto,
      ));
    }

    await provider.createCards(cards);
    if (!mounted) return;
    setState(() {
      _creating = false;
      _progress = null;
    });
    AppToast.success(context, message: '已导入 ${cards.length} 个地点');
    context.pushReplacement('/guide/${created.objectId}');
  }

  Future<void> _importIntoExisting(GuideProvider provider,
      List<ParsedPlace> places, String destination) async {
    final guide = widget.targetGuide!;
    await provider.loadGuideDetail(guide.objectId!);
    if (!mounted) return;
    final baseOrder = provider.currentCards.length;
    final cards = <CardItem>[];
    for (var i = 0; i < places.length; i++) {
      double? lat;
      double? lng;
      if (_geocode) {
        if (mounted) {
          setState(() =>
              _progress = '正在补坐标 ${i + 1}/${places.length}：${places[i].name}');
        }
        try {
          final query = destination.isEmpty
              ? '${places[i].name} ${guide.destination}'
              : '${places[i].name} $destination';
          final results =
              await PlaceSearchService.search(keywords: query, limit: 1);
          if (results.isNotEmpty) {
            final (gLat, gLng) = CoordinateConverter.wgs84ToGcj02(
              results.first.latitude,
              results.first.longitude,
            );
            lat = gLat;
            lng = gLng;
          }
        } catch (_) {}
      }
      final fill = fillEstimatedCost(places[i].type, places[i].cost);
      cards.add(CardItem(
        type: places[i].type,
        locationName: places[i].name,
        travelDate: importDateForOffset(
            guide.startDate, guide.endDate, places[i].dayOffset),
        time: places[i].time,
        latitude: lat,
        longitude: lng,
        sortOrder: baseOrder + i,
        guideId: guide.objectId!,
        estimatedCost: fill.cost,
        estimatedCostAuto: fill.auto,
      ));
    }
    await provider.createCards(cards);
    if (!mounted) return;
    setState(() {
      _creating = false;
      _progress = null;
    });
    AppToast.success(context, message: '已导入 ${cards.length} 个地点');
    Navigator.of(context).pop();
  }

  String _chipLabel(ParsedPlace place) {
    final parts = <String>[
      if (place.dayOffset != null) 'D${place.dayOffset! + 1}',
      place.name,
    ];
    if (place.time != null) parts.add(place.time!);
    if (place.type != CardType.spot) parts.add(place.type.displayName);
    if (place.cost != null) {
      parts
          .add('¥${place.cost!.toStringAsFixed(place.cost! % 1 == 0 ? 0 : 2)}');
    }
    return parts.join(' · ');
  }

  /// 导入前汇总：站点数 / 分日分布 / 预计花费 / 缺坐标数，
  /// 批量操作先看清再确认（规格第八节操作减负）。
  Widget _buildImportSummary() {
    final selected =
        _candidates.where((c) => _selected.contains(c.name)).toList();
    final t = context.tokens;
    final estimated = selected.fold<double>(
        0, (sum, c) => sum + fillEstimatedCost(c.type, c.cost).cost);
    final byDay = <int, int>{};
    for (final c in selected) {
      final d = (c.dayOffset ?? 0) + 1;
      byDay[d] = (byDay[d] ?? 0) + 1;
    }
    final dayText = byDay.length <= 1
        ? ''
        : ' · ${byDay.entries.map((e) => 'D${e.key} ${e.value}站').join(' / ')}';
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        selected.isEmpty
            ? '还没勾选地点，勾选后这里会汇总站点与预计花费'
            : '将导入 ${selected.length} 个站点$dayText\n'
                '预计花费约 ${formatMoney(estimated)}（含机器估算）\n'
                '缺坐标 ${selected.length} 个'
                '${_geocode ? '，导入时自动补，查不到保留名称' : '，导入后可在详情页补'}',
        style: TextStyle(fontSize: 13.sp, height: 1.6, color: t.inkSecondary),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('粘贴导入')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 32.h),
        children: [
          Text(
            '把攻略笔记或聊天记录粘贴进来，自动抽出地点，并识别时间、金额与吃/住类型，勾选后生成行程。',
            style: TextStyle(
              fontSize: 14.sp,
              color: context.tokens.inkSecondary,
            ),
          ),
          SizedBox(height: 16.h),
          TextField(
            controller: _textController,
            maxLines: 8,
            decoration: InputDecoration(
              hintText: '例如：\nDay1：洱海生态廊道、喜洲古镇、双廊\n第二天去大理古城和崇圣寺三塔…',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
              ),
              filled: true,
              fillColor: context.tokens.card,
            ),
          ),
          SizedBox(height: 12.h),
          FilledButton.icon(
            onPressed: _creating ? null : _extract,
            icon: const Icon(CupertinoIcons.wand_stars),
            label: const Text('抽取地点'),
            style: FilledButton.styleFrom(
              backgroundColor: context.tokens.buttonTintStrong,
              minimumSize: Size(double.infinity, 48.h),
            ),
          ),
          if (_extracted) ...[
            SizedBox(height: 20.h),
            Row(
              children: [
                Text(
                  '候选地点（已选 ${_selected.length}/${_candidates.length}）',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: context.tokens.ink,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => setState(() {
                    _selected
                      ..clear()
                      ..addAll(_candidates.map((c) => c.name));
                  }),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                  child: const Text('全选'),
                ),
                TextButton(
                  onPressed: () => setState(_selected.clear),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                  child: const Text('清空'),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _selected
                      ..clear()
                      ..addAll(_candidates
                          .where((c) => c.time != null)
                          .map((c) => c.name));
                  }),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                  child: const Text('只选有时间'),
                ),
              ],
            ),
            if (_candidates.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 16.h),
                child: Text(
                  '没有抽到地点。试试一行写一个地点名，或用顿号分隔。',
                  style: TextStyle(
                    color: context.tokens.inkSecondary,
                  ),
                ),
              )
            else
              Wrap(
                spacing: 8.w,
                runSpacing: 8.h,
                children: [
                  for (final place in _candidates)
                    FilterChip(
                      label: Text(_chipLabel(place)),
                      selected: _selected.contains(place.name),
                      onSelected: (value) => setState(() {
                        if (value) {
                          _selected.add(place.name);
                        } else {
                          _selected.remove(place.name);
                        }
                      }),
                      selectedColor:
                          context.tokens.primary.withValues(alpha: 0.18),
                      checkmarkColor: context.tokens.primary,
                    ),
                ],
              ),
            SizedBox(height: 20.h),
            TextField(
              controller: _titleController,
              onChanged: (_) => _titleDirty = true,
              decoration: const InputDecoration(
                labelText: '攻略标题',
                border: OutlineInputBorder(),
              ),
            ),
            SizedBox(height: 12.h),
            TextField(
              controller: _destinationController,
              onChanged: (_) => _destinationDirty = true,
              decoration: const InputDecoration(
                labelText: '目的地（可选，补坐标时更准）',
                border: OutlineInputBorder(),
              ),
            ),
            SizedBox(height: 12.h),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(CupertinoIcons.calendar),
              title: Text('出发日期',
                  style: TextStyle(fontSize: 15.sp, color: context.tokens.ink)),
              subtitle: Text(
                  '${_startDate.year}年${_startDate.month}月${_startDate.day}日'
                  '${_days > 1 ? ' 起共 $_days 天，按 Day 标记分日落位' : '（无 Day 标记的地点放第一天）'}',
                  style: TextStyle(
                      fontSize: 13.sp, color: context.tokens.inkSecondary)),
              trailing: const Icon(CupertinoIcons.chevron_right),
              onTap: _pickDate,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('自动补坐标',
                  style: TextStyle(fontSize: 15.sp, color: context.tokens.ink)),
              subtitle: Text('逐个用 OpenStreetMap 查询，每个约 1 秒；查不到的保留纯名称',
                  style: TextStyle(
                      fontSize: 13.sp, color: context.tokens.inkSecondary)),
              value: _geocode,
              onChanged: (value) => setState(() => _geocode = value),
            ),
            SizedBox(height: 16.h),
            _buildImportSummary(),
            SizedBox(height: 16.h),
            if (_progress != null) ...[
              Row(
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(child: Text(_progress!)),
                ],
              ),
              SizedBox(height: 12.h),
            ],
            FilledButton.icon(
              onPressed: _creating ? null : _create,
              icon: const Icon(CupertinoIcons.checkmark),
              label: Text(widget.targetGuide != null
                  ? '导入到本攻略（${_selected.length} 个地点）'
                  : '生成行程（${_selected.length} 个地点）'),
              style: FilledButton.styleFrom(
                backgroundColor: context.tokens.buttonTintStrong,
                minimumSize: Size(double.infinity, 50.h),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
