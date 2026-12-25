import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/card_item.dart';
import '../../models/guide.dart';
import '../../providers/guide_provider.dart';
import '../../services/local_guide_store.dart';
import '../../theme/design_tokens.dart';
import '../../utils/memory_stats.dart';
import '../../widgets/common/app_toast.dart';
import '../../widgets/common/create_guide_dialog.dart';
import '../../widgets/common/modern_loading.dart';
import '../../widgets/guide/share_image_card.dart';
import '../../widgets/guide/journal_section.dart';
import '../../theme/app_tokens.dart';

/// 足迹与每晚三句话（记忆尾巴，克制版）：
/// 足迹统计 + 按攻略写三句话 + 分享卡文本。
class MemoryPage extends StatefulWidget {
  /// 嵌入底栏 tab 时不带 AppBar，改左对齐大标题「足迹」（对齐规格）。
  final bool embedded;

  const MemoryPage({super.key, this.embedded = false});

  @override
  State<MemoryPage> createState() => _MemoryPageState();
}

class _MemoryPageState extends State<MemoryPage> {
  final _store = LocalGuideStore();
  final _lineControllers = List.generate(3, (_) => TextEditingController());
  FootprintStats? _stats;
  List<String> _cities = [];
  List<Achievement> _achievements = [];
  Guide? _selectedGuide;
  List<CardItem> _selectedCards = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    for (final c in _lineControllers) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final provider = context.read<GuideProvider>();
    if (provider.guides.isEmpty) {
      await provider.loadGuides(refresh: true);
    }
    if (!mounted) return;
    final cards = await provider.cardsForFootprint();
    final stats = computeFootprint(provider.guides, cards);
    final nightlyCount = await _store.countNightlyNotesWritten();
    if (!mounted) return;
    setState(() {
      _cities = completedCities(provider.guides);
      _achievements =
          computeAchievements(stats, nightlyNotesWritten: nightlyCount);
    });
    final preferred = provider.guides.where((g) => g.status == 'completed');
    final selected = preferred.isNotEmpty
        ? preferred.first
        : (provider.guides.isNotEmpty ? provider.guides.first : null);
    setState(() => _stats = stats);
    if (selected != null) await _selectGuide(selected, cards: cards);
  }

  Future<void> _selectGuide(Guide guide, {List<CardItem>? cards}) async {
    final provider = context.read<GuideProvider>();
    var guideCards = (cards ?? await provider.cardsForFootprint())
        .where((c) => c.guideId == guide.objectId)
        .toList();
    // 云端模式下 cardsForFootprint 只有当前攻略卡片；选了别的攻略时
    // 分享卡只带标题信息，不为此额外拉全量数据。
    if (guideCards.isEmpty &&
        provider.currentGuide?.objectId == guide.objectId) {
      guideCards = provider.currentCards;
    }
    final note = guide.objectId == null
        ? const ['', '', '']
        : await _store.loadNightlyNote(guide.objectId!);
    if (!mounted) return;
    setState(() {
      _selectedGuide = guide;
      _selectedCards = guideCards;
      for (var i = 0; i < 3; i++) {
        _lineControllers[i].text = note[i];
      }
    });
  }

  Future<void> _saveNote() async {
    final guide = _selectedGuide;
    if (guide?.objectId == null) return;
    await _store.saveNightlyNote(
      guide!.objectId!,
      _lineControllers.map((c) => c.text).toList(),
    );
    if (mounted) AppToast.success(context, message: '三句话已存好');
  }

  void _shareCard() {
    final guide = _selectedGuide;
    if (guide == null) return;
    Share.share(
      buildGuideShareText(
        guide,
        _selectedCards,
        nightlyNote: _lineControllers.map((c) => c.text).toList(),
      ),
      subject: guide.title,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<GuideProvider>();
    final stats = _stats;

    // 加载骨架（规格第八节）：统计未就绪先骨架，不闪 0。
    if (stats == null) {
      return Scaffold(
        appBar: widget.embedded ? null : AppBar(title: const Text('足迹与回忆')),
        body: SafeArea(
          bottom: false,
          child: AppSkeletonList(
            itemCount: 3,
            padding: EdgeInsets.fromLTRB(
                16.w, 16.h, 16.w, widget.embedded ? 110.h : 32.h),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: widget.embedded ? null : AppBar(title: const Text('足迹与回忆')),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
              16.w, 16.h, 16.w, widget.embedded ? 110.h : 32.h),
          children: [
            if (widget.embedded) ...[
              Text(
                '足迹',
                style: TextStyle(
                  fontSize: 34.sp,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                  height: 1.15,
                  color: context.tokens.ink,
                ),
              ),
              SizedBox(height: 12.h),
            ],
            Container(
              padding: EdgeInsets.all(20.r),
              decoration: BoxDecoration(
                gradient: context.tokens.softGradient,
                borderRadius: BorderRadius.circular(DesignTokens.radiusLg),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '我的足迹',
                    style: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.w600,
                      color: context.tokens.ink,
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _stat('完成旅行', '${stats.completedGuides}'),
                      _stat('去过城市', '${stats.cities}'),
                      _stat('去过地点', '${stats.places}'),
                      _stat('旅行天数', '${stats.travelDays}'),
                    ],
                  ),
                  SizedBox(height: 12.h),
                  Text(
                    stats.completedGuides == 0
                        ? '完成第一趟旅行后，这里会点亮你的足迹。'
                        : '已经走过 ${stats.cities} 座城市，把回忆留下来吧。',
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: context.tokens.inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (_cities.isNotEmpty) ...[
              SizedBox(height: 24.h),
              Text(
                '城市点亮墙',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                  color: context.tokens.ink,
                ),
              ),
              SizedBox(height: 12.h),
              Wrap(
                spacing: 8.w,
                runSpacing: 8.h,
                children: [
                  for (final city in _cities)
                    Chip(
                      avatar: Icon(CupertinoIcons.placemark_fill,
                          size: 16.sp, color: context.tokens.accentInk),
                      label: Text(city),
                      backgroundColor: context.tokens.accentContainer,
                      side: BorderSide.none,
                    ),
                ],
              ),
            ],
            if (_achievements.isNotEmpty) ...[
              SizedBox(height: 24.h),
              Text(
                '成就徽章',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                  color: context.tokens.ink,
                ),
              ),
              SizedBox(height: 12.h),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 10.h,
                  crossAxisSpacing: 10.w,
                  childAspectRatio: 0.92,
                ),
                itemCount: _achievements.length,
                itemBuilder: (context, index) {
                  final a = _achievements[index];
                  return Container(
                    padding: EdgeInsets.all(10.r),
                    decoration: BoxDecoration(
                      color: a.unlocked
                          ? context.tokens.card
                          : context.tokens.cardAlt,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          a.unlocked
                              ? CupertinoIcons.rosette
                              : CupertinoIcons.lock,
                          size: 26.sp,
                          color: a.unlocked
                              ? context.tokens.accentInk
                              : context.tokens.inkHint,
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          a.title,
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w600,
                            color: a.unlocked
                                ? context.tokens.ink
                                : context.tokens.inkHint,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          a.unlocked
                              ? a.description
                              : '${a.progress}/${a.target} · ${a.description}',
                          style: TextStyle(
                            fontSize: 10.sp,
                            color: context.tokens.inkSecondary,
                          ),
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
            if (_selectedGuide != null) ...[
              SizedBox(height: 24.h),
              JournalSection(
                guide: _selectedGuide!,
                cards: _selectedCards,
                nightlyNote: _lineControllers.map((c) => c.text).toList(),
              ),
            ],
            SizedBox(height: 24.h),
            Text(
              '每晚三句话',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w600,
                color: context.tokens.ink,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              '不用写游记：今天最开心的、最好吃的、最想再来一次的，各一句。',
              style: TextStyle(
                fontSize: 13.sp,
                color: context.tokens.inkSecondary,
              ),
            ),
            SizedBox(height: 16.h),
            if (provider.guides.isEmpty) ...[
              Text(
                '还没有攻略。先创建一份，完成旅行后足迹会点亮城市，三句话也能写在这里。',
                style: TextStyle(
                  color: context.tokens.inkSecondary,
                  height: 1.5,
                ),
              ),
              SizedBox(height: 14.h),
              FilledButton.icon(
                onPressed: () async {
                  final guide = await CreateGuideDialog.show(context);
                  if (guide == null || !context.mounted) return;
                  final created =
                      await context.read<GuideProvider>().createGuide(guide);
                  if (!context.mounted) return;
                  if (created?.objectId != null) {
                    AppToast.success(context, message: '攻略创建成功');
                    await _load();
                  } else {
                    AppToast.error(context, message: '创建失败，请重试');
                  }
                },
                icon: const Icon(CupertinoIcons.plus, size: 16),
                label: const Text('新建攻略'),
                style: FilledButton.styleFrom(
                  backgroundColor: context.tokens.buttonTintStrong,
                  foregroundColor: context.tokens.buttonForeground,
                  minimumSize: const Size(0, 44),
                ),
              ),
            ] else ...[
              DropdownButtonFormField<Guide>(
                initialValue: _selectedGuide,
                decoration: const InputDecoration(
                  labelText: '选择攻略',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final guide in provider.guides)
                    DropdownMenuItem(value: guide, child: Text(guide.title)),
                ],
                onChanged: (guide) {
                  if (guide != null) _selectGuide(guide);
                },
              ),
              SizedBox(height: 16.h),
              for (var i = 0; i < 3; i++) ...[
                TextField(
                  controller: _lineControllers[i],
                  decoration: InputDecoration(
                    labelText: ['今天最开心的', '今天最好吃的', '最想再来一次的'][i],
                    border: const OutlineInputBorder(),
                  ),
                ),
                SizedBox(height: 12.h),
              ],
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _saveNote,
                      icon: const Icon(CupertinoIcons.bookmark),
                      label: const Text('存好三句话'),
                      style: FilledButton.styleFrom(
                        backgroundColor: context.tokens.buttonTintStrong,
                        minimumSize: Size(0, 48.h),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _shareCard,
                      icon: const Icon(CupertinoIcons.share),
                      label: const Text('分享卡'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: Size(0, 48.h),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12.h),
              OutlinedButton.icon(
                onPressed: _selectedGuide == null
                    ? null
                    : () => shareGuideImage(
                          context,
                          guide: _selectedGuide!,
                          cards: _selectedCards,
                          nightlyNote:
                              _lineControllers.map((c) => c.text).toList(),
                          stats: _stats,
                        ),
                icon: const Icon(CupertinoIcons.photo),
                label: const Text('生成手账分享图'),
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(double.infinity, 48.h),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 24.sp,
            fontWeight: FontWeight.w600,
            color: context.tokens.ink,
          ),
        ),
        SizedBox(height: 2.h),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.sp,
            color: context.tokens.inkSecondary,
          ),
        ),
      ],
    );
  }
}
