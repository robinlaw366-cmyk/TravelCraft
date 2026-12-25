import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/offline_pack_store.dart';
import '../../theme/design_tokens.dart';
import '../../utils/app_date_utils.dart';
import '../../utils/budget.dart';
import '../../utils/offline_pack.dart';
import '../../widgets/common/app_toast.dart';
import '../../widgets/common/modern_loading.dart';
import '../../widgets/common/undo_snack_bar.dart';
import '../../theme/app_tokens.dart';

/// 离线行程包列表：断网也能打开看行程。
/// 不含地图瓦片（OSM 公共瓦片政策禁止预下载），界面明示。
class OfflinePacksPage extends StatefulWidget {
  const OfflinePacksPage({super.key});

  @override
  State<OfflinePacksPage> createState() => _OfflinePacksPageState();
}

class _OfflinePacksPageState extends State<OfflinePacksPage> {
  final OfflinePackStore _store = OfflinePackStore();
  List<OfflinePack> _packs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final packs = await _store.loadPacks();
    if (mounted) {
      setState(() {
        _packs = packs;
        _loading = false;
      });
    }
  }

  Future<void> _importFromText() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('导入离线包'),
        content: TextField(
          controller: controller,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: '粘贴离线包 JSON 文本',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('导入'),
          ),
        ],
      ),
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    try {
      final pack = OfflinePack.decode(text);
      await _store.savePack(pack);
      await _load();
      if (mounted) {
        AppToast.success(context, message: '已导入「${pack.guide.title}」');
      }
    } on FormatException catch (e) {
      if (mounted) AppToast.error(context, message: e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('离线行程包'),
        actions: [
          IconButton(
            onPressed: _importFromText,
            icon: const Icon(CupertinoIcons.arrow_down_doc),
            tooltip: '导入 JSON',
          ),
        ],
      ),
      body: _loading
          ? const AppSkeletonList(itemCount: 2)
          : ListView(
              padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 32.h),
              children: [
                Container(
                  padding: EdgeInsets.all(12.r),
                  decoration: BoxDecoration(
                    color: context.tokens.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
                  ),
                  child: Text(
                    '离线包包含行程、坐标、体检和分享文本，断网也能看。'
                    '不含地图瓦片（开源地图政策不允许预下载），'
                    '断网时地图底图可能空白。',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: context.tokens.inkSecondary,
                    ),
                  ),
                ),
                SizedBox(height: 16.h),
                if (_packs.isEmpty)
                  Padding(
                    padding: EdgeInsets.only(top: 48.h),
                    child: Column(
                      children: [
                        Text(
                          '还没有离线包\n在攻略详情右上角菜单里「离线行程包」保存，断网也能看',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: context.tokens.inkSecondary,
                          ),
                        ),
                        SizedBox(height: 16.h),
                        OutlinedButton.icon(
                          onPressed: _importFromText,
                          icon: const Icon(CupertinoIcons.arrow_down_doc,
                              size: 16),
                          label: const Text('导入离线包 JSON'),
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 44)),
                        ),
                      ],
                    ),
                  ),
                for (final pack in _packs) _buildPackCard(pack, isDark),
              ],
            ),
    );
  }

  Widget _buildPackCard(OfflinePack pack, bool isDark) {
    final guide = pack.guide;
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: context.tokens.card,
        borderRadius: BorderRadius.circular(DesignTokens.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  guide.title,
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: context.tokens.ink,
                  ),
                ),
              ),
              IconButton(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: () async {
                  await _store.deletePack(guide.objectId);
                  await _load();
                  if (!mounted) return;
                  showUndoSnackBar(
                    context,
                    message: '已删除离线包「${guide.title}」',
                    onUndo: () async {
                      await _store.savePack(pack);
                      await _load();
                    },
                  );
                },
                icon: Icon(CupertinoIcons.trash,
                    size: 20.sp,
                    color: context.tokens.error.withValues(alpha: 0.7)),
                tooltip: '删除离线包',
              ),
            ],
          ),
          Text(
            '${guide.destination} · '
            '${AppDateUtils.formatDateRange(guide.startDate, guide.endDate)} · '
            '${pack.cards.length} 个站点 · 体检 ${pack.healthScore} 分',
            style: TextStyle(
              fontSize: 12.sp,
              color: context.tokens.inkSecondary,
            ),
          ),
          if (guide.totalBudget != null)
            Text(
              '预算 ${formatMoney(guide.totalBudget!)} · '
              '预计花费 ${formatMoney(estimatedCostTotal(pack.cards))}',
              style: TextStyle(
                fontSize: 12.sp,
                color: context.tokens.inkSecondary,
              ),
            ),
          SizedBox(height: 8.h),
          Row(
            children: [
              OutlinedButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OfflinePackDetailPage(pack: pack),
                  ),
                ),
                child: const Text('打开查看'),
              ),
              SizedBox(width: 8.w),
              OutlinedButton(
                onPressed: () => AppToast.copy(
                  context,
                  text: pack.encode(),
                  successMessage: '离线包 JSON 已复制',
                ),
                child: const Text('复制 JSON'),
              ),
              SizedBox(width: 8.w),
              OutlinedButton(
                onPressed: () =>
                    Share.share(pack.encode(), subject: guide.title),
                child: const Text('分享'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 离线包只读详情：断网可看完整行程。
class OfflinePackDetailPage extends StatelessWidget {
  final OfflinePack pack;

  const OfflinePackDetailPage({super.key, required this.pack});

  @override
  Widget build(BuildContext context) {
    final sorted = List.of(pack.cards)
      ..sort((a, b) {
        final byDay = a.travelDate.compareTo(b.travelDate);
        if (byDay != 0) return byDay;
        return a.sortOrder.compareTo(b.sortOrder);
      });
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(pack.guide.title),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 32.h),
        children: [
          Text(
            '离线查看 · 体检 ${pack.healthScore} 分'
            '${pack.healthIssueTitles.isEmpty ? '' : ' · ${pack.healthIssueTitles.length} 条提醒'}',
            style: TextStyle(
              fontSize: 13.sp,
              color: context.tokens.inkSecondary,
            ),
          ),
          for (final title in pack.healthIssueTitles)
            Padding(
              padding: EdgeInsets.only(top: 4.h),
              child: Text('· $title',
                  style: TextStyle(
                      fontSize: 12.sp, color: context.tokens.warningInk)),
            ),
          SizedBox(height: 12.h),
          for (final card in sorted)
            Padding(
              padding: EdgeInsets.only(bottom: 8.h),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppDateUtils.formatDateCN(card.travelDate),
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: context.tokens.inkSecondary,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(
                      '${card.time ?? ''} ${card.locationName}'
                              '${card.estimatedCost != null ? ' · ${formatMoney(card.estimatedCost!)}' : ''}'
                          .trim(),
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: context.tokens.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          SizedBox(height: 16.h),
          OutlinedButton.icon(
            onPressed: () =>
                Share.share(pack.shareText, subject: pack.guide.title),
            icon: const Icon(CupertinoIcons.share, size: 16),
            label: const Text('分享行程文本'),
          ),
        ],
      ),
    );
  }
}
