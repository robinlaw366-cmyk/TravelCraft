import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../../providers/theme_provider.dart';
import '../../services/fragment_store.dart';
import '../../services/journal_book_store.dart';
import '../../services/photo_vault.dart';
import '../../theme/app_tokens.dart';
import '../../theme/design_tokens.dart';
import '../../widgets/ui/ios_grouped_list.dart';
import 'help_page.dart';
import 'settings_page.dart';

/// 我的：只剩手账统计与设置。旧版工具（足迹/离线包/示例行程/
/// 登录云同步）已整体删除，手账与素材都在这台设备上。
class ProfilePageContent extends StatefulWidget {
  const ProfilePageContent({super.key});

  @override
  State<ProfilePageContent> createState() => _ProfilePageContentState();
}

class _ProfilePageContentState extends State<ProfilePageContent> {
  int _books = 0;
  int _pages = 0;
  int _materials = 0;
  int? _photoBytes;
  bool _cleaning = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final books = await JournalBookStore().load();
    final fragments = await FragmentStore().load();
    final photos = await PhotoVault.usage();
    if (!mounted) return;
    setState(() {
      _books = books.length;
      _pages = books.fold(0, (sum, b) => sum + b.pages.length);
      _materials = fragments.length;
      _photoBytes = photos.bytes;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final themeProvider = context.watch<ThemeProvider>();
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 6.h),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '我的',
                  style: TextStyle(
                    fontSize: 34.sp,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                    height: 1.15,
                    color: t.ink,
                  ),
                ),
              ),
            ),
            SizedBox(height: 8.h),
            Container(
              margin: EdgeInsets.symmetric(horizontal: DesignTokens.spacingMd),
              padding: EdgeInsets.symmetric(vertical: 16.h),
              decoration: BoxDecoration(
                color: t.card,
                borderRadius: BorderRadius.circular(AppRadius.card),
              ),
              child: Row(
                children: [
                  _stat('手账本', '$_books'),
                  Container(width: 0.5, height: 36.h, color: t.outlineSoft),
                  _stat('页', '$_pages'),
                  Container(width: 0.5, height: 36.h, color: t.outlineSoft),
                  _stat('素材', '$_materials'),
                ],
              ),
            ),
            SizedBox(height: 20.h),
            IosGroupedCard(
              children: [
                IosListRow(
                  icon: themeProvider.isDarkMode
                      ? CupertinoIcons.moon_fill
                      : CupertinoIcons.sun_max_fill,
                  brickColor: t.brickIndigo,
                  title: '深色模式',
                  trailing: Switch(
                    value: themeProvider.isDarkMode,
                    onChanged: (_) => themeProvider.toggleTheme(),
                  ),
                ),
                const IosRowDivider(),
                IosListRow(
                  icon: CupertinoIcons.gear_solid,
                  brickColor: t.brickGray,
                  title: '设置',
                  showChevron: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SettingsPage()),
                  ),
                ),
                const IosRowDivider(),
                IosListRow(
                  icon: CupertinoIcons.question_circle_fill,
                  brickColor: t.brickAmber,
                  title: '帮助与反馈',
                  showChevron: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const HelpPage()),
                  ),
                ),
                const IosRowDivider(),
                IosListRow(
                  icon: CupertinoIcons.square_arrow_up_fill,
                  brickColor: t.brickTeal,
                  title: '导出备份',
                  subtitle: '全部手账复制到剪贴板，自己存好',
                  showChevron: true,
                  onTap: () async {
                    final json = await JournalBookStore().exportJson();
                    await Clipboard.setData(ClipboardData(text: json));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('备份已复制，粘到备忘录存好')));
                  },
                ),
                const IosRowDivider(),
                IosListRow(
                  icon: CupertinoIcons.square_arrow_down_fill,
                  brickColor: t.brickAmber,
                  title: '导入备份',
                  subtitle: '粘贴备份内容，按本子合并，不删现有的',
                  showChevron: true,
                  onTap: () async {
                    final controller = TextEditingController();
                    final raw = await showDialog<String>(
                      context: context,
                      builder: (c) => AlertDialog(
                        title: const Text('导入备份'),
                        content: TextField(
                          controller: controller,
                          maxLines: 6,
                          decoration:
                              const InputDecoration(hintText: '把备份内容粘到这里'),
                        ),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(c),
                              child: const Text('取消')),
                          TextButton(
                              onPressed: () =>
                                  Navigator.pop(c, controller.text.trim()),
                              child: const Text('合并进来')),
                        ],
                      ),
                    );
                    if (raw == null || raw.isEmpty || !context.mounted) return;
                    try {
                      // 导入会覆盖同 id 本子：先留快照，合并后可撤销，
                      // 与删本/删页/删元素同一撤销口径。
                      final before = await JournalBookStore().load();
                      final count = await JournalBookStore().importJson(raw);
                      await _load();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(count == 0
                            ? '这份备份比现有手账旧，没覆盖任何一本'
                            : '已合并 $count 本手账'),
                        action: count == 0
                            ? null
                            : SnackBarAction(
                                label: '撤销',
                                onPressed: () async {
                                  await JournalBookStore().saveAll(before);
                                  await _load();
                                },
                              ),
                      ));
                    } catch (_) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('这份内容不像旅记备份，没动现有手账')));
                    }
                  },
                ),
                const IosRowDivider(),
                // 本机空间可见但不打扰（2.13.0，与小程序同口径）：
                // 点按只清无任何引用且过宽限期的照片，结果明说。
                IosListRow(
                  icon: CupertinoIcons.archivebox_fill,
                  brickColor: t.brickGray,
                  title: '本机空间',
                  subtitle: _cleaning
                      ? '清理中…'
                      : _photoBytes == null
                          ? '点按清理无用照片'
                          : '照片 ${(_photoBytes! / 1048576).toStringAsFixed(1)} MB · 点按清理无用照片',
                  showChevron: true,
                  onTap: _cleaning
                      ? null
                      : () async {
                          setState(() => _cleaning = true);
                          final r = await PhotoVault.cleanupOrphans();
                          final photos = await PhotoVault.usage();
                          if (!mounted || !context.mounted) return;
                          setState(() {
                            _cleaning = false;
                            _photoBytes = photos.bytes;
                          });
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text(r.removed > 0
                                ? '已清理 ${r.removed} 张无用照片，腾出 ${(r.freedBytes / 1048576).toStringAsFixed(1)} MB'
                                : '没有无用照片，空间很干净'),
                          ));
                        },
                ),
                const IosRowDivider(),
                IosListRow(
                  icon: CupertinoIcons.info_circle_fill,
                  brickColor: t.inkHint,
                  title: '关于',
                  showChevron: true,
                  onTap: () => showAboutDialog(
                    context: context,
                    applicationName: '旅记',
                    applicationVersion: '2.14.0',
                    applicationLegalese: '© 2026 旅记 · 一本手账，记下这一路',
                  ),
                ),
              ],
            ),
            SizedBox(height: 100.h),
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, String value) {
    final t = context.tokens;
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 22.sp,
              fontWeight: FontWeight.w600,
              color: t.ink,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            label,
            style: TextStyle(fontSize: 13.sp, color: t.inkSecondary),
          ),
        ],
      ),
    );
  }
}
