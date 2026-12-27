import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../models/journal_book.dart';
import '../../services/fragment_store.dart';
import '../../services/journal_book_store.dart';
import '../../services/photo_vault.dart';
import '../../theme/app_tokens.dart';
import '../../theme/motion_tokens.dart';
import '../../theme/paper_tokens.dart';
import '../../utils/journal_layout.dart';
import '../../utils/money_mask.dart';
import 'journal_canvas.dart';

const _uuid = Uuid();

/// 统一反馈语言：暖纸底 + 墨字 + 可选撤销，成功/失败/提示同一副面孔。
void _paperSnack(BuildContext context, String message,
    {VoidCallback? onUndo, VoidCallback? onRetry}) {
  final p = context.paper;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message, style: TextStyle(color: p.inkWarm)),
      backgroundColor: p.paperCard,
      behavior: SnackBarBehavior.floating,
      // 浮在底部 dock/胶囊导航上方，不挡拇指区；4 秒够看清够撤销。
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 96),
      duration: const Duration(seconds: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PaperRadius.card),
        side: BorderSide(color: p.hairlineWarm, width: 0.8),
      ),
      action: onUndo != null
          ? SnackBarAction(
              label: '撤销', textColor: p.terracotta, onPressed: onUndo)
          : onRetry != null
              ? SnackBarAction(
                  label: '再试一次', textColor: p.terracotta, onPressed: onRetry)
              : null,
    ));
}

/// 书架首屏：最近几页 + 手账本列表。工具功能退幕后。
class BookshelfPage extends StatefulWidget {
  final List<JournalBook>? initialBooks; // 截图/测试注入
  const BookshelfPage({super.key, this.initialBooks});
  @override
  State<BookshelfPage> createState() => _BookshelfPageState();
}

class _BookshelfPageState extends State<BookshelfPage> {
  List<JournalBook> _books = [];
  bool _loading = true;
  String _query = '';
  final _searchController = TextEditingController();

  List<String> get _allTags =>
      {for (final b in _books) ...b.allTags}.take(8).toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.initialBooks != null) {
      setState(() {
        _books = widget.initialBooks!;
        _loading = false;
      });
      return;
    }
    final books = await JournalBookStore().loadOrMigrate();
    if (!mounted) return;
    setState(() {
      _books = books;
      _loading = false;
    });
  }

  /// 新本子免填表：点一下就建好打开，名字事后长按改。
  Future<void> _newBook() async {
    final now = DateTime.now();
    final book = JournalBookStore.newBook('${now.month}月${now.day}日的手账', '');
    await JournalBookStore().upsert(book);
    if (!mounted) return;
    setState(() => _books = [book, ..._books]);
    _open(book, editing: true);
  }

  /// 首次使用 30 秒第一页：选照片 → 自动成页 → 直接进编排。
  Future<void> _firstPageFromPhotos() async {
    final picked = await ImagePicker().pickMultiImage();
    if (picked.isEmpty || !mounted) return;
    final kept = [for (final f in picked) await PhotoVault.keep(f.path)];
    if (!mounted) return;
    final now = DateTime.now();
    final elements = arrangeCollage([
      for (var i = 0; i < picked.length; i++)
        CanvasElement(
          id: 'el-${_uuid.v4()}',
          type: CanvasElementType.photo,
          content: kept[i],
          x: 0.5,
          y: 0.5,
          width: 0.66,
          z: i + 1,
          colorSeed: i % 6,
        ),
    ]);
    final book = JournalBook(
      id: 'book-${_uuid.v4()}',
      title: '${now.month}月${now.day}日的手账',
      destination: '',
      updatedAt: now,
      coverSeed: now.millisecondsSinceEpoch % 6,
      pages: [
        JournalPage(id: 'page-${_uuid.v4()}', date: now, elements: elements),
      ],
    );
    await JournalBookStore().upsert(book);
    if (!mounted) return;
    setState(() => _books = [book, ..._books]);
    _open(book, editing: true);
  }

  Future<void> _openExample() async {
    final book = JournalBookStore.exampleBook();
    await JournalBookStore().upsert(book);
    if (!mounted) return;
    setState(() => _books = [book, ..._books]);
    _open(book);
  }

  Future<void> _bookMenu(JournalBook book) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.paper.paperCard,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(CupertinoIcons.pencil),
            title: const Text('改个名字'),
            onTap: () {
              Navigator.pop(c);
              _rename(book);
            },
          ),
          ListTile(
            leading: const Icon(CupertinoIcons.trash),
            title: const Text('删掉这本'),
            subtitle: const Text('删了也能撤销'),
            onTap: () async {
              Navigator.pop(c);
              await JournalBookStore().delete(book.id);
              if (!mounted) return;
              setState(
                  () => _books = _books.where((b) => b.id != book.id).toList());
              _paperSnack(context, '《${book.title}》已删掉', onUndo: () async {
                await JournalBookStore().upsert(book);
                if (mounted) setState(() => _books = [book, ..._books]);
              });
            },
          ),
        ]),
      ),
    );
  }

  Future<void> _rename(JournalBook book) async {
    final controller = TextEditingController(text: book.title);
    final title = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('改个名字'),
        content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(hintText: '本子名')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(c, controller.text.trim()),
              child: const Text('就它了')),
        ],
      ),
    );
    if (title == null || title.isEmpty || title == book.title) return;
    final updated = book.copyWith(title: title, updatedAt: DateTime.now());
    await JournalBookStore().upsert(updated);
    if (mounted) {
      setState(() => _books = [
            for (final b in _books) b.id == book.id ? updated : b,
          ]);
    }
  }

  Future<void> _open(JournalBook book,
      {int pageIndex = -1, bool editing = false}) async {
    final updated = await Navigator.of(context).push<JournalBook>(
      MaterialPageRoute(
          builder: (_) => JournalBookPage(
              book: book,
              initialPageIndex: pageIndex,
              initialEditing: editing)),
    );
    if (updated != null && mounted) {
      setState(() {
        _books = [
          for (final b in _books) b.id == updated.id ? updated : b,
        ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final p = context.paper;
    final q = _query.trim();
    bool matches(JournalBook b, JournalPage pg) =>
        q.isEmpty ||
        b.title.contains(q) ||
        b.destination.contains(q) ||
        pg.tags.any((t) => t.contains(q)) ||
        pg.elements.any(
            (e) => e.type != CanvasElementType.photo && e.content.contains(q));
    final recentPages = <(JournalBook, JournalPage, int)>[
      for (final b in _books)
        for (var i = b.pages.length - 1; i >= 0; i--)
          if (matches(b, b.pages[i])) (b, b.pages[i], i),
    ].take(q.isEmpty ? 8 : 30).toList();
    final shownBooks = q.isEmpty
        ? _books
        : _books
            .where((b) =>
                b.pages.any((pg) => matches(b, pg)) || b.title.contains(q))
            .toList();
    return Scaffold(
      backgroundColor: p.paper,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 120),
          children: [
            // B 刊头：kicker + 大标题 + 粗细双线，朱红只留一处。
            Row(children: [
              Text('TRAVEL JOURNAL',
                  style: Folio.kickerStyle.copyWith(color: p.inkWarmSecondary)),
              const SizedBox(width: 8),
              Container(width: 6, height: 6, color: p.vermilion),
              const Spacer(),
              Text(Folio.bookNo(_books.length - 1 < 0 ? 0 : _books.length - 1),
                  style: Folio.kickerStyle.copyWith(color: p.inkWarmSecondary)),
            ]),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Text('手账本',
                    style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        color: p.inkWarm)),
              ),
              FilledButton.tonalIcon(
                onPressed: _newBook,
                icon: const Icon(CupertinoIcons.add, size: 18),
                label: const Text('新本子'),
              ),
            ]),
            const SizedBox(height: 12),
            Container(height: 2.5, color: p.inkWarm),
            const SizedBox(height: 3),
            Container(height: 0.8, color: p.inkWarm),
            const SizedBox(height: 12),
            Text('翻一翻最近几页，或者打开一本慢慢编。',
                style: TextStyle(color: p.inkWarmSecondary)),
            if (_books.isNotEmpty) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: '找旧页：本子名、地点、tag、一句话',
                  prefixIcon: const Icon(CupertinoIcons.search, size: 18),
                  suffixIcon: q.isEmpty
                      ? null
                      : IconButton(
                          tooltip: '清掉搜索',
                          icon: const Icon(CupertinoIcons.clear_circled_solid,
                              size: 18),
                          onPressed: () => setState(() {
                            _query = '';
                            _searchController.clear();
                          }),
                        ),
                  isDense: true,
                  filled: true,
                  fillColor: p.paperCard,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(PaperRadius.card),
                    borderSide: BorderSide(color: p.hairlineWarm, width: 0.8),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(PaperRadius.card),
                    borderSide: BorderSide(color: p.hairlineWarm, width: 0.8),
                  ),
                ),
              ),
            ],
            if (_books.isNotEmpty && _allTags.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (var i = 0; i < _allTags.length; i++)
                  _FilterTag(
                    label: _allTags[i],
                    seed: i + 1,
                    selected: q == _allTags[i],
                    onTap: () => setState(() {
                      _query = q == _allTags[i] ? '' : _allTags[i];
                      _searchController.text = _query;
                    }),
                  ),
              ]),
            ],
            const SizedBox(height: 32),
            if (_loading)
              const _PaperSkeleton()
            else if (_books.isEmpty)
              _EmptyBooks(
                  onPhotos: _firstPageFromPhotos,
                  onExample: _openExample,
                  onNew: _newBook)
            else ...[
              _ShelfSectionTitle(
                  title: q.isEmpty ? '最近几页' : '找到的页',
                  folio: q.isEmpty ? 'RECENT PAGES' : 'SEARCH'),
              if (recentPages.isEmpty) ...[
                const SizedBox(height: 16),
                _EmptyPaper(
                    icon: CupertinoIcons.search,
                    title: '没找到「$q」',
                    hint: '换个词试试，或者清掉搜索翻最近几页。',
                    actionLabel: '清掉搜索',
                    onAction: () => setState(() {
                          _query = '';
                          _searchController.clear();
                        })),
              ],
              const SizedBox(height: 16),
              SizedBox(
                height: 232,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  itemCount: recentPages.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 18),
                  itemBuilder: (_, i) {
                    final (book, page, pageIndex) = recentPages[i];
                    return _StaggerIn(
                      index: i,
                      child: _PolaroidPage(
                        book: book,
                        page: page,
                        index: pageIndex,
                        total: book.pages.length,
                        onTap: () => _open(book, pageIndex: pageIndex),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 40),
              _ShelfSectionTitle(title: '我的本子', folio: 'THE SHELF'),
              const SizedBox(height: 16),
              for (var i = 0; i < shownBooks.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: _StaggerIn(
                    index: i,
                    child: _BookRow(
                        book: shownBooks[i],
                        index: i,
                        onTap: () => _open(shownBooks[i]),
                        onLongPress: () => _bookMenu(shownBooks[i]),
                        onMenu: () => _bookMenu(shownBooks[i])),
                  ),
                ),
              // mostly empty：虚线空书位邀请，不填满卡片墙。
              _EmptySlot(onTap: _newBook),
              const SizedBox(height: 8),
              Text('—  ${t.isDark ? '夜灯下' : '纸上'}慢慢编，不赶时间  —',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: p.inkWarmSecondary)),
            ],
          ],
        ),
      ),
    );
  }
}

/// 刊头式小节题：标题 + 英文 folio + 发丝线。
class _ShelfSectionTitle extends StatelessWidget {
  final String title;
  final String folio;
  const _ShelfSectionTitle({required this.title, required this.folio});
  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    return Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(title,
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w700, color: p.inkWarm)),
          const SizedBox(width: 10),
          Text(folio,
              style: Folio.kickerStyle
                  .copyWith(fontSize: 10, color: p.inkWarmSecondary)),
          const SizedBox(width: 12),
          Expanded(child: Container(height: 0.8, color: p.hairlineWarm)),
        ]);
  }
}

/// 入场 stagger：前 6 项淡入+微升，spring <300ms；
/// 减少动态只保留淡入（更温和不全关）。
class _StaggerIn extends StatelessWidget {
  final int index;
  final Widget child;
  const _StaggerIn({required this.index, required this.child});
  @override
  Widget build(BuildContext context) {
    final reduced = MotionTokens.reduced(context);
    final delay = index < MotionTokens.staggerMaxItems
        ? MotionTokens.staggerStep * index
        : Duration.zero;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: MotionTokens.duration(context, MotionTokens.spring) + delay,
      curve: MotionTokens.curveSpring,
      builder: (_, v, child) => Opacity(
        opacity: v.clamp(0, 1),
        child: Transform.translate(
            offset: Offset(0, reduced ? 0 : 8 * (1 - v)), child: child),
      ),
      child: child,
    );
  }
}

/// 按压材质反馈：纸卡微缩回弹；减少动态只变透明。
class _Pressable extends StatefulWidget {
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget child;
  const _Pressable(
      {required this.onTap, this.onLongPress, required this.child});
  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final reduced = MotionTokens.reduced(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down && !reduced ? 0.98 : 1,
        duration: MotionTokens.duration(context, MotionTokens.spring),
        curve: MotionTokens.curveSpring,
        child: AnimatedOpacity(
          opacity: _down ? 0.82 : 1,
          duration: MotionTokens.duration(context, MotionTokens.press),
          child: widget.child,
        ),
      ),
    );
  }
}

/// 胶带条：半透明 + 微倾斜，压角固定拍立得/封面。
class _Tape extends StatelessWidget {
  final int seed;
  final double width;
  const _Tape({required this.seed, this.width = 64});
  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    return Transform.rotate(
      angle: CollageGrammar.tiltRad(seed),
      child: Container(
        width: width,
        height: 18,
        decoration: BoxDecoration(
          color: p.tape(seed),
          border: Border.symmetric(
              vertical: BorderSide(
                  color: p.paperCard.withValues(alpha: 0.5), width: 1)),
        ),
      ),
    );
  }
}

/// 最近几页拍立得：白边+宽注脚+胶带压角+folio 页码，零外阴影靠底色差。
class _PolaroidPage extends StatelessWidget {
  final JournalBook book;
  final JournalPage page;
  final int index;
  final int total;
  final VoidCallback onTap;
  const _PolaroidPage(
      {required this.book,
      required this.page,
      required this.index,
      required this.total,
      required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    return Semantics(
      button: true,
      label: '打开《${book.title}》第 ${index + 1} 页',
      child: _Pressable(
        onTap: onTap,
        child: Transform.rotate(
          angle: CollageGrammar.tiltRad(index + 1) * 0.6,
          child: SizedBox(
            width: 168,
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                padding: const EdgeInsets.fromLTRB(
                    CollageGrammar.polaroidSide,
                    CollageGrammar.polaroidSide,
                    CollageGrammar.polaroidSide,
                    6),
                decoration: BoxDecoration(
                  color: p.polaroid,
                  borderRadius: BorderRadius.circular(PaperRadius.polaroid),
                  border: Border.all(color: p.hairlineWarm, width: 0.8),
                ),
                child: Column(children: [
                  SizedBox(
                      width: 126,
                      height: 168,
                      child: JournalCanvas(page: page, style: book.style)),
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(
                      child: Text(book.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12, color: PaperTokens.polaroidInk)),
                    ),
                    Text(Folio.pageNo(index, total),
                        style: const TextStyle(
                            fontSize: 11, color: PaperTokens.polaroidMuted)),
                  ]),
                ]),
              ),
              Positioned(
                  top: -8, left: 52, child: _Tape(seed: index, width: 64)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// MUJI 纸签 tag：未漂白纸签直角微圆角 + 左上小色块，替代圆角胶囊。
class _PaperTag extends StatelessWidget {
  final String tag;
  final int seed;
  const _PaperTag({required this.tag, required this.seed});
  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
      decoration: BoxDecoration(
        color: p.paperCard,
        borderRadius: BorderRadius.circular(PaperRadius.tag),
        border: Border.all(color: p.hairlineWarm, width: 0.8),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 7, height: 7, color: p.tagBlock(seed)),
        const SizedBox(width: 5),
        Text(tag, style: TextStyle(fontSize: 12, color: p.inkWarm)),
      ]),
    );
  }
}

/// 虚线空书位：mostly empty 邀请位。
class _EmptySlot extends StatelessWidget {
  final VoidCallback onTap;
  const _EmptySlot({required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    return _Pressable(
      onTap: onTap,
      child: CustomPaint(
        painter: _DashedBorderPainter(color: p.hairlineWarm),
        child: SizedBox(
          height: 76,
          child: Center(
            child: Text('下一本，留给下一次出发',
                style: TextStyle(color: p.inkWarmSecondary)),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  const _DashedBorderPainter({required this.color});
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final rrect = RRect.fromRectAndRadius(
        Offset.zero & size, const Radius.circular(PaperRadius.card));
    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
        d += 11;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => old.color != color;
}

class _EmptyBooks extends StatelessWidget {
  final VoidCallback onPhotos;
  final VoidCallback onExample;
  final VoidCallback onNew;
  const _EmptyBooks(
      {required this.onPhotos, required this.onExample, required this.onNew});
  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    return Padding(
      padding: const EdgeInsets.only(top: 40),
      child: Column(children: [
        Icon(CupertinoIcons.book, size: 54, color: p.inkWarmSecondary),
        const SizedBox(height: 14),
        Text('还没有手账本',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w700, color: p.inkWarm)),
        const SizedBox(height: 6),
        Text('选几张照片，机器替你编成第一页。\n30 秒就能做出一页。',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.inkWarmSecondary, height: 1.45)),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: onPhotos,
          icon: const Icon(CupertinoIcons.photo_on_rectangle, size: 18),
          label: const Text('选照片做第一页'),
          style: FilledButton.styleFrom(minimumSize: const Size(220, 52)),
        ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          TextButton(
              onPressed: onExample,
              style: TextButton.styleFrom(minimumSize: const Size(120, 48)),
              child: const Text('先看示例')),
          TextButton(
              onPressed: onNew,
              style: TextButton.styleFrom(minimumSize: const Size(120, 48)),
              child: const Text('建空白本')),
        ]),
      ]),
    );
  }
}

/// 书架上的真书：弹力绳书脊+黄铜圆点+内芯页边错位+Obi 编号腰封感，
/// 零外阴影，深度靠层叠错位与底色差。
class _BookRow extends StatelessWidget {
  final JournalBook book;
  final int index;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onMenu;
  const _BookRow(
      {required this.book,
      required this.index,
      required this.onTap,
      this.onLongPress,
      this.onMenu});
  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    final updated =
        '${book.updatedAt.month.toString().padLeft(2, '0')}.${book.updatedAt.day.toString().padLeft(2, '0')}';
    return _Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
        decoration: BoxDecoration(
          color: p.paperCard,
          borderRadius: BorderRadius.circular(PaperRadius.card),
          border: Border.all(color: p.hairlineWarm, width: 0.8),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // 封面：内芯错位两层 + 弹力绳竖线 + 黄铜圆点 + 胶带压角。
          SizedBox(
            width: 78,
            height: 104,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(
                  left: 5,
                  top: 4,
                  right: -3,
                  bottom: -3,
                  child: Container(
                      decoration: BoxDecoration(
                          color: p.paperDeep,
                          borderRadius:
                              BorderRadius.circular(PaperRadius.cover),
                          border:
                              Border.all(color: p.hairlineWarm, width: 0.8)))),
              Positioned(
                  left: 2.5,
                  top: 2,
                  right: -1,
                  bottom: -1,
                  child: Container(
                      decoration: BoxDecoration(
                          color: p.paperEdge,
                          borderRadius:
                              BorderRadius.circular(PaperRadius.cover)))),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(PaperRadius.cover),
                  border: Border.all(color: p.hairlineWarm, width: 0.8),
                ),
                clipBehavior: Clip.antiAlias,
                child: _CoverArt(book: book),
              ),
              // 弹力绳：竖线 + 黄铜圆点（Traveler's Notebook）。
              Positioned(
                  left: 9,
                  top: 0,
                  bottom: 0,
                  child: Container(
                      width: 1.6, color: p.inkWarm.withValues(alpha: 0.55))),
              Positioned(
                  left: 6,
                  bottom: 10,
                  child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                          color: p.brass, shape: BoxShape.circle))),
              Positioned(
                  top: -7, right: 6, child: _Tape(seed: index + 2, width: 44)),
            ]),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Text(Folio.bookNo(index),
                      style: Folio.kickerStyle
                          .copyWith(fontSize: 10, color: p.terracotta)),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Container(height: 0.8, color: p.hairlineWarm)),
                ]),
                const SizedBox(height: 8),
                Text(book.title,
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: p.inkWarm)),
                const SizedBox(height: 5),
                // Tombstone 说明牌行：地点 · 页数 · 更新，无数据不占位。
                Text(
                    '${book.destination.isEmpty ? '旅行' : book.destination} · ${book.pages.length} 页 · $updated 更新',
                    style: TextStyle(fontSize: 13, color: p.inkWarmSecondary)),
                if (book.allTags.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (var i = 0; i < book.allTags.take(4).length; i++)
                      _PaperTag(tag: book.allTags[i], seed: i + index),
                  ]),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: '改名或删除',
            icon: Icon(CupertinoIcons.ellipsis,
                size: 20, color: p.inkWarmSecondary),
            onPressed: onMenu,
          ),
        ]),
      ),
    );
  }
}

/// 封面：第一张真照片优先（我们的照片），没有才生成风景。
class _CoverArt extends StatelessWidget {
  final JournalBook book;
  const _CoverArt({required this.book});
  @override
  Widget build(BuildContext context) {
    for (final page in book.pages) {
      for (final e in page.elements) {
        if (e.type == CanvasElementType.photo && e.content.isNotEmpty) {
          return Image.file(File(PhotoVault.resolveDisplay(e.content)),
              fit: BoxFit.cover,
              cacheWidth: 240,
              errorBuilder: (_, __, ___) =>
                  GeneratedLandscape(seed: book.coverSeed + book.id.hashCode));
        }
      }
    }
    return GeneratedLandscape(seed: book.coverSeed + book.id.hashCode);
  }
}

/// 纸色骨架：呼吸的纸块，不用灰条与转圈。
class _PaperSkeleton extends StatefulWidget {
  const _PaperSkeleton();
  @override
  State<_PaperSkeleton> createState() => _PaperSkeletonState();
}

class _PaperSkeletonState extends State<_PaperSkeleton>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    final reduced = MotionTokens.reduced(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => Opacity(
        opacity: reduced ? 0.7 : 0.45 + _c.value * 0.35,
        child: Column(children: [
          for (final h in [150.0, 104.0, 104.0])
            Container(
              height: h,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: p.paperDeep,
                borderRadius: BorderRadius.circular(PaperRadius.card),
                border: Border.all(color: p.hairlineWarm, width: 0.8),
              ),
            ),
        ]),
      ),
    );
  }
}

/// 素材页：素材盘——便签纸轮换、纸签 tag、选目标页编入。
class MaterialsPage extends StatefulWidget {
  final List<Fragment>? initialFragments;
  const MaterialsPage({super.key, this.initialFragments});
  @override
  State<MaterialsPage> createState() => _MaterialsPageState();
}

class _MaterialsPageState extends State<MaterialsPage> {
  List<Fragment> _fragments = [];
  String? _filterTag;
  final _batchIds = <String>{};
  bool get _batchMode => _batchIds.isNotEmpty;
  final _controller = TextEditingController();
  final _inputFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    if (widget.initialFragments != null) {
      _fragments = widget.initialFragments!;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final list = await FragmentStore().load();
    if (mounted) setState(() => _fragments = list);
  }

  Future<void> _add() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    await FragmentStore().add(text);
    _controller.clear();
    // 筛选开着时新素材可能被藏起来：清掉筛选，让它立刻出现在眼前。
    if (mounted) setState(() => _filterTag = null);
    await _load();
    if (mounted) _paperSnack(context, '记下了，tag 已贴好');
  }

  Future<void> _deleteFragment(Fragment f) async {
    final before = List<Fragment>.of(_fragments);
    await FragmentStore().remove(f.id);
    if (!mounted) return;
    setState(() {
      _fragments = _fragments.where((x) => x.id != f.id).toList();
      _batchIds.remove(f.id);
    });
    _paperSnack(context, '这条素材已删掉', onUndo: () async {
      await FragmentStore().replaceAll(before);
      if (mounted) setState(() => _fragments = before);
    });
  }

  /// 编入前选目标本与目标页（默认最近本最近页，一步确认）。
  Future<void> _weaveIn(Fragment f) => _weaveMany([f]);

  /// 批量编入：多选素材一次选目标页，全部落页，不再逐件跳页。
  Future<void> _weaveMany(List<Fragment> frags) async {
    final store = JournalBookStore();
    final books = await store.load();
    if (!mounted) return;
    if (books.isEmpty) {
      _paperSnack(context, '先建一本手账，再把素材编进去');
      return;
    }
    var book = books.first;
    var pageIndex = book.pages.isEmpty ? 0 : book.pages.length - 1;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: context.paper.paperCard,
      builder: (c) => StatefulBuilder(
        builder: (c, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('编到哪一页',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: context.paper.inkWarm)),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final b in books)
                  ChoiceChip(
                    label: Text(b.title),
                    selected: book.id == b.id,
                    onSelected: (_) => setSheet(() {
                      book = b;
                      pageIndex = b.pages.isEmpty ? 0 : b.pages.length - 1;
                    }),
                  ),
              ]),
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                for (var i = 0;
                    i < (book.pages.isEmpty ? 1 : book.pages.length);
                    i++)
                  ChoiceChip(
                    label: Text(Folio.pageNo(
                        i, book.pages.isEmpty ? 1 : book.pages.length)),
                    selected: pageIndex == i,
                    onSelected: (_) => setSheet(() => pageIndex = i),
                  ),
              ]),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('编进去')),
            ]),
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    final page = book.pages.isEmpty
        ? JournalPage(id: 'page-${_uuid.v4()}')
        : book.pages[pageIndex];
    var z = page.elements.length + 1;
    final elements = [...page.elements];
    for (var fi = 0; fi < frags.length; fi++) {
      final f = frags[fi];
      elements.add(CanvasElement(
        id: 'el-${_uuid.v4()}',
        type: CanvasElementType.text,
        content: f.text,
        x: 0.5,
        y: (0.30 + fi * 0.16).clamp(0.12, 0.82),
        width: 0.76,
        z: z++,
      ));
      final tags = inferTags(f.text);
      for (var i = 0; i < tags.length; i++) {
        elements.add(CanvasElement(
          id: 'el-${_uuid.v4()}',
          type: CanvasElementType.tag,
          content: tags[i],
          x: 0.3 + i * 0.24,
          y: (0.38 + fi * 0.16).clamp(0.2, 0.92),
          width: 0.3,
          rotation: CollageGrammar.tiltRad(i + 1) * 0.7,
          z: z++,
          colorSeed: i,
        ));
      }
    }
    final pages = book.pages.isEmpty
        ? [page.copyWith(elements: elements)]
        : [
            for (var i = 0; i < book.pages.length; i++)
              i == pageIndex
                  ? page.copyWith(elements: elements)
                  : book.pages[i],
          ];
    final before = book;
    await store.upsert(book.copyWith(pages: pages, updatedAt: DateTime.now()));
    if (!mounted) return;
    setState(() => _batchIds.clear());
    _paperSnack(
        context, '${frags.length} 件素材已编入《${book.title}》第 ${pageIndex + 1} 页',
        onUndo: () => store.upsert(before));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    final allTags = {
      for (final f in _fragments) ...inferTags(f.text),
    }.toList();
    final shown = _filterTag == null
        ? _fragments
        : _fragments
            .where((f) => inferTags(f.text).contains(_filterTag))
            .toList();
    return Scaffold(
      backgroundColor: p.paper,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
              children: [
                Text('MATERIALS',
                    style:
                        Folio.kickerStyle.copyWith(color: p.inkWarmSecondary)),
                const SizedBox(height: 8),
                Text('素材盘',
                    style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        color: p.inkWarm)),
                const SizedBox(height: 10),
                Container(height: 2.5, color: p.inkWarm),
                const SizedBox(height: 3),
                Container(height: 0.8, color: p.inkWarm),
                const SizedBox(height: 12),
                Text('随手记一句，tag 机器来贴，事后编进页里。',
                    style: TextStyle(color: p.inkWarmSecondary)),
                if (allTags.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    _FilterTag(
                        label: '全部',
                        seed: 0,
                        selected: _filterTag == null,
                        onTap: () => setState(() => _filterTag = null)),
                    for (var i = 0; i < allTags.length; i++)
                      _FilterTag(
                          label: allTags[i],
                          seed: i + 1,
                          selected: _filterTag == allTags[i],
                          onTap: () => setState(() => _filterTag =
                              _filterTag == allTags[i] ? null : allTags[i])),
                  ]),
                ],
                const SizedBox(height: 20),
                if (shown.isEmpty)
                  _EmptyPaper(
                      icon: CupertinoIcons.square_stack_3d_up,
                      title: _filterTag == null ? '素材盘还空着' : '这个 tag 下还没有素材',
                      hint: _filterTag == null
                          ? '点下面记一句，tag 机器来贴。'
                          : '清掉筛选，或者记一条新的。',
                      actionLabel: _filterTag == null ? '记第一条' : '看全部',
                      onAction: () => _filterTag == null
                          ? _inputFocus.requestFocus()
                          : setState(() => _filterTag = null)),
                for (var i = 0; i < shown.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _StaggerIn(
                        index: i,
                        child: _MaterialNote(
                            fragment: shown[i],
                            index: i,
                            selected: _batchIds.contains(shown[i].id),
                            batchMode: _batchMode,
                            onToggleSelect: () => setState(() =>
                                _batchIds.contains(shown[i].id)
                                    ? _batchIds.remove(shown[i].id)
                                    : _batchIds.add(shown[i].id)),
                            onDelete: () => _deleteFragment(shown[i]),
                            onWeave: () => _weaveIn(shown[i]))),
                  ),
              ],
            ),
          ),
          if (_batchMode)
            Container(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              color: p.paperDeep,
              child: Row(children: [
                Text('已选 ${_batchIds.length} 件',
                    style: TextStyle(
                        color: p.inkWarm, fontWeight: FontWeight.w700)),
                const Spacer(),
                TextButton(
                    onPressed: () => setState(() => _batchIds.clear()),
                    child: const Text('取消')),
                FilledButton(
                  onPressed: () => _weaveMany([
                    for (final f in _fragments)
                      if (_batchIds.contains(f.id)) f,
                  ]),
                  child: const Text('批量编入页'),
                ),
              ]),
            ),
          // 底部 dock：随手记输入常驻拇指区，热区放大。
          Container(
            padding: EdgeInsets.fromLTRB(
                20, 10, 20, MediaQuery.paddingOf(context).bottom + 84),
            decoration: BoxDecoration(
              color: p.paperCard,
              border:
                  Border(top: BorderSide(color: p.hairlineWarm, width: 0.8)),
            ),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: _inputFocus,
                  decoration: const InputDecoration(
                    hintText: '比如：喜洲粑粑好吃绝了',
                    border: OutlineInputBorder(),
                    isDense: false,
                  ),
                  onSubmitted: (_) => _add(),
                ),
              ),
              const SizedBox(width: 10),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _controller,
                builder: (_, v, __) => FilledButton(
                    onPressed: v.text.trim().isEmpty ? null : _add,
                    style:
                        FilledButton.styleFrom(minimumSize: const Size(72, 52)),
                    child: const Text('记下')),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _FilterTag extends StatelessWidget {
  final String label;
  final int seed;
  final bool selected;
  final VoidCallback? onTap;
  const _FilterTag(
      {required this.label,
      required this.seed,
      required this.selected,
      required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    return _Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
        decoration: BoxDecoration(
          color: selected ? p.paperDeep : p.paperCard,
          borderRadius: BorderRadius.circular(PaperRadius.tag),
          border: Border.all(
              color: selected ? p.terracotta : p.hairlineWarm,
              width: selected ? 1.4 : 0.8),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 7, height: 7, color: p.tagBlock(seed)),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  color: p.inkWarm,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
        ]),
      ),
    );
  }
}

/// 素材便签：纸色轮换 + 胶带压角 + 纸签 tag + folio 编号。
class _MaterialNote extends StatelessWidget {
  final Fragment fragment;
  final int index;
  final VoidCallback onWeave;
  final bool selected;
  final bool batchMode;
  final VoidCallback? onToggleSelect;
  final VoidCallback? onDelete;
  const _MaterialNote(
      {required this.fragment,
      required this.index,
      required this.onWeave,
      this.selected = false,
      this.batchMode = false,
      this.onToggleSelect,
      this.onDelete});
  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    final noteColors = [p.paperCard, p.paperDeep, p.polaroid];
    final tags = inferTags(fragment.text);
    return Stack(clipBehavior: Clip.none, children: [
      GestureDetector(
        onLongPress: onDelete,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 12),
          decoration: BoxDecoration(
            color: noteColors[index % noteColors.length],
            borderRadius: BorderRadius.circular(PaperRadius.card),
            border: Border.all(
                color: selected ? p.terracotta : p.hairlineWarm,
                width: selected ? 1.6 : 0.8),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('M.${(index + 1).toString().padLeft(2, '0')}',
                        style: Folio.kickerStyle
                            .copyWith(fontSize: 10, color: p.terracotta)),
                    const SizedBox(height: 6),
                    Text(fragment.text,
                        style: TextStyle(
                            fontSize: 16, color: p.inkWarm, height: 1.35)),
                    if (tags.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        for (var i = 0; i < tags.length; i++)
                          _PaperTag(tag: tags[i], seed: i + index),
                      ]),
                    ],
                  ]),
            ),
            Column(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                tooltip: selected ? '取消选择' : '多选批量编入',
                icon: Icon(
                    selected
                        ? CupertinoIcons.checkmark_circle_fill
                        : CupertinoIcons.circle,
                    color: selected ? p.terracotta : p.inkWarmSecondary),
                onPressed: onToggleSelect,
              ),
              if (!batchMode) ...[
                TextButton(
                  onPressed: onWeave,
                  style: TextButton.styleFrom(minimumSize: const Size(64, 48)),
                  child: const Text('编入页'),
                ),
                IconButton(
                  tooltip: '删掉这条（可撤销）',
                  icon: Icon(CupertinoIcons.trash,
                      size: 18, color: p.inkWarmSecondary),
                  onPressed: onDelete,
                ),
              ],
            ]),
          ]),
        ),
      ),
      Positioned(top: -8, left: 24, child: _Tape(seed: index, width: 52)),
    ]);
  }
}

/// 空状态纸化：线描图标 + 纸卡 + 手账语气，不用 emoji。
class _EmptyPaper extends StatelessWidget {
  final IconData icon;
  final String title;
  final String hint;
  final String? actionLabel;
  final VoidCallback? onAction;
  const _EmptyPaper(
      {required this.icon,
      required this.title,
      required this.hint,
      this.actionLabel,
      this.onAction});
  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      decoration: BoxDecoration(
        color: p.paperCard,
        borderRadius: BorderRadius.circular(PaperRadius.card),
        border: Border.all(color: p.hairlineWarm, width: 0.8),
      ),
      child: Column(children: [
        Icon(icon, size: 44, color: p.inkWarmSecondary),
        const SizedBox(height: 12),
        Text(title,
            style: TextStyle(
                fontSize: 17, fontWeight: FontWeight.w700, color: p.inkWarm)),
        const SizedBox(height: 6),
        Text(hint,
            textAlign: TextAlign.center,
            style: TextStyle(color: p.inkWarmSecondary, height: 1.4)),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 14),
          FilledButton.tonal(
              onPressed: onAction,
              style: FilledButton.styleFrom(minimumSize: const Size(140, 48)),
              child: Text(actionLabel!)),
        ],
      ]),
    );
  }
}

/// 一本手账：翻页阅读 + 自由拼贴编辑 + 长拼图分享。
class JournalBookPage extends StatefulWidget {
  final JournalBook book;
  final int initialPageIndex;
  final bool initialEditing;
  const JournalBookPage(
      {super.key,
      required this.book,
      this.initialPageIndex = -1,
      this.initialEditing = false});
  @override
  State<JournalBookPage> createState() => _JournalBookPageState();
}

class _JournalBookPageState extends State<JournalBookPage> {
  late JournalBook _book;
  int _pageIndex = 0;
  bool _editing = false;
  bool _snap = true;
  String? _selectedId;
  final _undo = UndoStack();
  String? _pendingGestureSnapshot;
  int _flipDirection = 1;
  bool _editedThisSession = false;
  bool _savedOnce = false;

  JournalPage get _page => _book.pages[_pageIndex];

  @override
  void initState() {
    super.initState();
    _book = widget.book.pages.isEmpty
        ? widget.book.copyWith(pages: [JournalPage(id: 'page-${_uuid.v4()}')])
        : widget.book;
    _pageIndex = widget.initialPageIndex < 0
        ? 0
        : widget.initialPageIndex.clamp(0, _book.pages.length - 1);
    _editing = widget.initialEditing;
    if (widget.initialPageIndex < 0) {
      // 没指定页（不是搜索定位）就回到上次读到的那页。
      JournalBookStore().lastPage(_book.id).then((index) {
        if (index != null && mounted) {
          setState(() => _pageIndex = index.clamp(0, _book.pages.length - 1));
        }
      });
    }
  }

  Future<void> _persist() async {
    _book = _book.copyWith(updatedAt: DateTime.now());
    await JournalBookStore().upsert(_book);
    // 保存可见：落盘完成才亮「已保存」，不提前报喜。
    if (mounted && !_savedOnce) setState(() => _savedOnce = true);
  }

  void _setElements(List<CanvasElement> elements, {bool snapshot = false}) {
    _editedThisSession = true;
    if (snapshot) _undo.push(encodeElements(_page.elements));
    setState(() {
      _book = _book.copyWith(pages: [
        for (var i = 0; i < _book.pages.length; i++)
          i == _pageIndex ? _page.copyWith(elements: elements) : _book.pages[i],
      ]);
    });
  }

  void _addElement(CanvasElementType type, String content,
      {double width = 0.42}) {
    final id = 'el-${_uuid.v4()}';
    _setElements([
      ..._page.elements,
      CanvasElement(
        id: id,
        type: type,
        content: content,
        x: 0.5,
        y: 0.5,
        width: width,
        rotation: type == CanvasElementType.tag ? -0.05 : 0,
        z: _page.elements.length + 1,
        colorSeed: _page.elements.length % 6,
      ),
    ], snapshot: true);
    setState(() => _selectedId = id);
    _persist();
  }

  Future<void> _addPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked != null) {
      _addElement(CanvasElementType.photo, await PhotoVault.keep(picked.path),
          width: 0.66);
    }
  }

  Future<void> _addText() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('加一句注脚'),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(c, controller.text.trim()),
              child: const Text('放上去')),
        ],
      ),
    );
    if (text != null && text.isNotEmpty) {
      _addElement(CanvasElementType.text, text, width: 0.7);
    }
  }

  void _deleteSelected() {
    if (_selectedId == null) return;
    _setElements(_page.elements.where((e) => e.id != _selectedId).toList(),
        snapshot: true);
    setState(() => _selectedId = null);
    _persist();
    _paperSnack(context, '已拿掉这一件', onUndo: _undoOnce);
  }

  CanvasElement? get _selected {
    for (final e in _page.elements) {
      if (e.id == _selectedId) return e;
    }
    return null;
  }

  void _undoOnce() {
    final prev = _undo.undo(encodeElements(_page.elements));
    if (prev != null) {
      _setElements(decodeElements(prev));
      _persist();
    }
  }

  void _redoOnce() {
    final next = _undo.redo(encodeElements(_page.elements));
    if (next != null) {
      _setElements(decodeElements(next));
      _persist();
    }
  }

  void _flipTo(int index) {
    if (index < 0 || index >= _book.pages.length || index == _pageIndex) {
      return;
    }
    setState(() {
      _flipDirection = index > _pageIndex ? 1 : -1;
      _pageIndex = index;
      _selectedId = null;
    });
    JournalBookStore().rememberPage(_book.id, index);
  }

  /// 主编辑（双击/工具条「编辑」）：tag/文字/票根/天气/地图改内容，
  /// 照片换图，贴纸换一枚。tag 可编辑，不再删重建。
  Future<void> _editElement(CanvasElement e) async {
    if (e.type == CanvasElementType.photo) {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null) return;
      final kept = await PhotoVault.keep(picked.path);
      _setElements([
        for (final el in _page.elements)
          el.id == e.id ? el.copyWith(content: kept) : el,
      ], snapshot: true);
      _persist();
      return;
    }
    if (e.type == CanvasElementType.sticker) {
      const names = ['star', 'heart', 'flower', 'sun', 'moon'];
      final next = names[(names.indexOf(e.content) + 1) % names.length];
      _setElements([
        for (final el in _page.elements)
          el.id == e.id ? el.copyWith(content: next) : el,
      ], snapshot: true);
      _persist();
      return;
    }
    final controller = TextEditingController(text: e.content);
    final title = switch (e.type) {
      CanvasElementType.tag => '改这个 tag',
      CanvasElementType.text => '改这句注脚',
      CanvasElementType.ticket => '改票根文案',
      CanvasElementType.weather => '改天气邮戳',
      CanvasElementType.mapCard => '改地点名',
      _ => '编辑',
    };
    final text = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(c, controller.text.trim()),
              child: const Text('就这样')),
        ],
      ),
    );
    if (text == null || text.isEmpty || text == e.content) return;
    _setElements([
      for (final el in _page.elements)
        el.id == e.id ? el.copyWith(content: text) : el,
    ], snapshot: true);
    _persist();
  }

  /// 更多（长按/工具条）：低频动作收这里，工具条只留 ≤4。
  Future<void> _moreSheet(CanvasElement e) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.paper.paperCard,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(CupertinoIcons.arrow_down),
            title: const Text('置于最下'),
            onTap: () {
              Navigator.pop(c);
              final minZ = _page.elements
                  .map((el) => el.z)
                  .reduce((a, b) => a < b ? a : b);
              _setElements([
                for (final el in _page.elements)
                  el.id == e.id ? el.copyWith(z: minZ - 1) : el,
              ], snapshot: true);
              _persist();
            },
          ),
          ListTile(
            leading: const Icon(CupertinoIcons.doc_on_doc),
            title: const Text('复制一份'),
            onTap: () {
              Navigator.pop(c);
              final id = 'el-${_uuid.v4()}';
              _setElements([
                ..._page.elements,
                CanvasElement(
                    id: id,
                    type: e.type,
                    content: e.content,
                    x: (e.x + 0.06).clamp(0.05, 0.95),
                    y: (e.y + 0.06).clamp(0.05, 0.95),
                    width: e.width,
                    scale: e.scale,
                    rotation: e.rotation,
                    z: _page.elements.length + 1,
                    colorSeed: e.colorSeed),
              ], snapshot: true);
              setState(() => _selectedId = id);
              _persist();
            },
          ),
          SwitchListTile(
            title: const Text('吸附对齐'),
            value: _snap,
            onChanged: (v) {
              setState(() => _snap = v);
              Navigator.pop(c);
            },
          ),
        ]),
      ),
    );
  }

  /// 模板：点预览即套，零确认，撤销兜底。
  void _applyTemplate(JournalTemplate template) {
    _setElements(applyTemplate(_page.elements, template), snapshot: true);
    _persist();
    _paperSnack(context, '已套「${template.label}」版式', onUndo: _undoOnce);
  }

  /// 加东西半屏浮层：与画布同视口，点素材直接落页中心自动置顶并选中。
  Future<void> _addSheet() async {
    final p = context.paper;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.paperCard,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(c).height * 0.56,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            children: [
              Center(
                child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                        color: p.hairlineWarm,
                        borderRadius: BorderRadius.circular(2))),
              ),
              const SizedBox(height: 14),
              Text('加到这一页',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: p.inkWarm)),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _ToolButton(
                    icon: CupertinoIcons.photo,
                    label: '照片',
                    onTap: () {
                      Navigator.pop(c);
                      _addPhoto();
                    }),
                _ToolButton(
                    icon: CupertinoIcons.textformat,
                    label: '文字',
                    onTap: () {
                      Navigator.pop(c);
                      _addText();
                    }),
                for (final tag in ['糗事', '踩坑', '好吃', '想再去', '看海', '纪念日'])
                  _ToolButton(
                    icon: CupertinoIcons.tag,
                    label: tag,
                    onTap: () {
                      Navigator.pop(c);
                      _addElement(CanvasElementType.tag, tag, width: 0.32);
                    },
                  ),
                for (final (name, icon, label) in const [
                  ('star', CupertinoIcons.star, '星星'),
                  ('heart', CupertinoIcons.heart, '爱心'),
                  ('flower', CupertinoIcons.sparkles, '小花'),
                  ('sun', CupertinoIcons.sun_max, '太阳'),
                  ('moon', CupertinoIcons.moon, '月亮'),
                ])
                  _ToolButton(
                    icon: icon,
                    label: label,
                    onTap: () {
                      Navigator.pop(c);
                      _addElement(CanvasElementType.sticker, name, width: 0.2);
                    },
                  ),
                _ToolButton(
                    icon: CupertinoIcons.ticket,
                    label: '票根',
                    onTap: () {
                      Navigator.pop(c);
                      _addElement(CanvasElementType.ticket, '票根 · 留个纪念',
                          width: 0.56);
                    }),
                _ToolButton(
                    icon: CupertinoIcons.placemark,
                    label: '地图',
                    onTap: () {
                      Navigator.pop(c);
                      _addElement(CanvasElementType.mapCard,
                          _book.destination.isEmpty ? '这里' : _book.destination,
                          width: 0.62);
                    }),
                _ToolButton(
                    icon: CupertinoIcons.sun_max,
                    label: '天气',
                    onTap: () {
                      Navigator.pop(c);
                      _addElement(CanvasElementType.weather, '晴 · 22°',
                          width: 0.36);
                    }),
              ]),
              if (_page.elements.length >= 2) ...[
                const SizedBox(height: 20),
                FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.pop(c);
                    _setElements(arrangeCollage(_page.elements),
                        snapshot: true);
                    _persist();
                    _paperSnack(context, '机器编好了，不喜欢可撤销', onUndo: _undoOnce);
                  },
                  icon: const Icon(CupertinoIcons.wand_stars, size: 18),
                  label: const Text('机器帮我编好看'),
                  style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 52)),
                ),
              ],
              const SizedBox(height: 20),
              Text('版式 · 点一下就套，可撤销',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: p.inkWarm)),
              const SizedBox(height: 10),
              Row(children: [
                for (final template in JournalTemplate.values) ...[
                  Expanded(
                    child: _Pressable(
                      onTap: () {
                        Navigator.pop(c);
                        _applyTemplate(template);
                      },
                      child: Column(children: [
                        JournalCanvas(
                          page: _page.copyWith(
                              elements:
                                  applyTemplate(_page.elements, template)),
                          style: _book.style,
                        ),
                        const SizedBox(height: 6),
                        Text(template.label,
                            style: TextStyle(color: p.inkWarmSecondary)),
                      ]),
                    ),
                  ),
                  if (template != JournalTemplate.values.last)
                    const SizedBox(width: 12),
                ],
              ]),
              const SizedBox(height: 20),
              Text('整本风格',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: p.inkWarm)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, children: [
                for (final style in JournalBookStyle.values)
                  ChoiceChip(
                    label: Text(style.label),
                    selected: _book.style == style,
                    onSelected: (_) {
                      setState(() => _book = _book.copyWith(style: style));
                      _persist();
                      Navigator.pop(c);
                    },
                  ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  /// 加页默认选图自动成页；空白页为次选。
  Future<void> _addPageAuto() async {
    final picked = await ImagePicker().pickMultiImage();
    if (picked.isEmpty) return;
    final kept = [for (final f in picked) await PhotoVault.keep(f.path)];
    final elements = arrangeCollage([
      for (var i = 0; i < picked.length; i++)
        CanvasElement(
          id: 'el-${_uuid.v4()}',
          type: CanvasElementType.photo,
          content: kept[i],
          x: 0.5,
          y: 0.5,
          width: 0.66,
          z: i + 1,
          colorSeed: i % 6,
        ),
    ]);
    setState(() {
      _book = _book.copyWith(pages: [
        ..._book.pages,
        JournalPage(
            id: 'page-${_uuid.v4()}', date: DateTime.now(), elements: elements),
      ]);
      _pageIndex = _book.pages.length - 1;
      _selectedId = null;
    });
    _persist();
    _paperSnack(context, '新的一页编好了', onUndo: _removeLastPage);
  }

  void _removeLastPage() {
    if (_book.pages.length <= 1) return;
    setState(() {
      _book =
          _book.copyWith(pages: _book.pages.sublist(0, _book.pages.length - 1));
      _pageIndex = _pageIndex.clamp(0, _book.pages.length - 1);
    });
    _persist();
  }

  Future<void> _pageMenu() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.paper.paperCard,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(CupertinoIcons.doc_on_doc),
            title: const Text('复制这一页'),
            onTap: () {
              Navigator.pop(c);
              final copy = JournalPage(
                id: 'page-${_uuid.v4()}',
                date: _page.date,
                weather: _page.weather,
                elements: [
                  for (final e in _page.elements)
                    CanvasElement(
                        id: 'el-${_uuid.v4()}',
                        type: e.type,
                        content: e.content,
                        x: e.x,
                        y: e.y,
                        width: e.width,
                        scale: e.scale,
                        rotation: e.rotation,
                        z: e.z,
                        colorSeed: e.colorSeed),
                ],
              );
              setState(() {
                _book = _book.copyWith(pages: [
                  ..._book.pages.sublist(0, _pageIndex + 1),
                  copy,
                  ..._book.pages.sublist(_pageIndex + 1),
                ]);
                _pageIndex++;
              });
              _persist();
              _paperSnack(context, '这一页复制好了');
            },
          ),
          if (_book.pages.length > 1)
            ListTile(
              leading: const Icon(CupertinoIcons.trash),
              title: const Text('删掉这一页'),
              subtitle: const Text('删了也能撤销'),
              onTap: () {
                Navigator.pop(c);
                final removed = _page;
                final at = _pageIndex;
                setState(() {
                  _book = _book.copyWith(pages: [
                    for (var i = 0; i < _book.pages.length; i++)
                      if (i != at) _book.pages[i],
                  ]);
                  _pageIndex = at.clamp(0, _book.pages.length - 1);
                  _selectedId = null;
                });
                _persist();
                _paperSnack(context, '这一页已删掉', onUndo: () {
                  setState(() {
                    _book = _book.copyWith(pages: [
                      ..._book.pages.sublist(0, at),
                      removed,
                      ..._book.pages.sublist(at),
                    ]);
                    _pageIndex = at;
                  });
                  _persist();
                });
              },
            ),
        ]),
      ),
    );
  }

  void _addBlankPage() {
    setState(() {
      _book = _book.copyWith(pages: [
        ..._book.pages,
        JournalPage(id: 'page-${_uuid.v4()}', date: DateTime.now()),
      ]);
      _pageIndex = _book.pages.length - 1;
      _selectedId = null;
    });
    _persist();
    _paperSnack(context, '空白页加好了', onUndo: _removeLastPage);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_book);
      },
      child: Scaffold(
        backgroundColor: p.paper,
        appBar: AppBar(
          backgroundColor: p.paper,
          elevation: 0,
          leading: IconButton(
            icon: Icon(CupertinoIcons.chevron_left, color: p.inkWarm),
            onPressed: () => Navigator.of(context).pop(_book),
          ),
          // 单行标题：页码在下方页码行，窄屏大字体不挤没书名。
          title: Text(_book.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.inkWarm, fontWeight: FontWeight.w700)),
          actions: [
            if (_editing) ...[
              IconButton(
                tooltip: '撤销',
                icon: Icon(CupertinoIcons.arrow_uturn_left, color: p.inkWarm),
                onPressed: _undo.canUndo ? _undoOnce : null,
              ),
              IconButton(
                tooltip: '重做',
                icon: Icon(CupertinoIcons.arrow_uturn_right, color: p.inkWarm),
                onPressed: _undo.canRedo ? _redoOnce : null,
              ),
            ],
            // 分享归阅读态：编辑选中态常驻可点目标守 ≤8，
            // 也避免编到一半分享出未定稿的样子。
            if (!_editing)
              IconButton(
                tooltip: '分享长拼图',
                icon: Icon(CupertinoIcons.share, color: p.inkWarm),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => LongCollagePage(book: _book)),
                ),
              ),
            TextButton(
              onPressed: () {
                final finishing = _editing;
                setState(() {
                  _editing = !_editing;
                  _selectedId = null;
                });
                if (finishing) {
                  _persist();
                  if (_editedThisSession) {
                    _paperSnack(context, '这一页编好了');
                  }
                  _editedThisSession = false;
                }
              },
              child: Text(_editing ? '完成' : '编排'),
            ),
          ],
        ),
        // B 中简化上下文单工具条：未选中只有「+」，选中 ≤4 动作。
        bottomNavigationBar: _editing
            ? Container(
                padding: EdgeInsets.fromLTRB(
                    16, 10, 16, MediaQuery.paddingOf(context).bottom + 10),
                decoration: BoxDecoration(
                  color: p.paperCard,
                  border: Border(
                      top: BorderSide(color: p.hairlineWarm, width: 0.8)),
                ),
                child: _selected == null
                    ? SizedBox(
                        height: 52,
                        child: Center(
                          child: FilledButton.icon(
                            onPressed: _addSheet,
                            icon: const Icon(CupertinoIcons.add, size: 20),
                            label: const Text('加东西'),
                            style: FilledButton.styleFrom(
                                minimumSize: const Size(160, 52)),
                          ),
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _ToolButton(
                              icon: CupertinoIcons.pencil,
                              label: '编辑',
                              onTap: () => _editElement(_selected!)),
                          _ToolButton(
                              icon: CupertinoIcons.arrow_up_to_line,
                              label: '置顶',
                              onTap: () {
                                final maxZ = _page.elements
                                    .map((e) => e.z)
                                    .reduce((x, y) => x > y ? x : y);
                                _setElements([
                                  for (final e in _page.elements)
                                    e.id == _selectedId
                                        ? e.copyWith(z: maxZ + 1)
                                        : e,
                                ], snapshot: true);
                                _persist();
                              }),
                          _ToolButton(
                              icon: CupertinoIcons.trash,
                              label: '删除',
                              onTap: _deleteSelected),
                          _ToolButton(
                              icon: CupertinoIcons.ellipsis,
                              label: '更多',
                              onTap: () => _moreSheet(_selected!)),
                        ],
                      ),
              )
            : null,
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 56),
          children: [
            GestureDetector(
              // 阅读态左右滑翻页（编辑态手势归元素，不抢）。
              onHorizontalDragEnd: _editing
                  ? null
                  : (d) {
                      final v = d.primaryVelocity ?? 0;
                      if (v < -240) _flipTo(_pageIndex + 1);
                      if (v > 240) _flipTo(_pageIndex - 1);
                    },
              child: AnimatedSwitcher(
                duration: MotionTokens.duration(context, MotionTokens.standard),
                switchInCurve: MotionTokens.curve,
                switchOutCurve: MotionTokens.curve,
                transitionBuilder: (child, anim) {
                  final reduced = MotionTokens.reduced(context);
                  return FadeTransition(
                    opacity: anim,
                    child: reduced
                        ? child
                        : SlideTransition(
                            position: Tween<Offset>(
                              begin: Offset(0.04 * _flipDirection, 0),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                  );
                },
                child: JournalCanvas(
                  key: ValueKey(_page.id),
                  page: _page,
                  style: _book.style,
                  editing: _editing,
                  selectedId: _selectedId,
                  snapEnabled: _snap,
                  onSelect: (id) => setState(() => _selectedId = id),
                  // 快照先挂起：真动了才进撤销栈，点选不污染、不清重做。
                  onGestureStart: () =>
                      _pendingGestureSnapshot = encodeElements(_page.elements),
                  onGestureEnd: () {
                    _pendingGestureSnapshot = null;
                    _persist(); // 松手落盘，拖完直接返回也不丢
                  },
                  onDoubleTapElement: _editElement,
                  onLongPressElement: _moreSheet,
                  onTapBlank: () => setState(() => _selectedId = null),
                  onChanged: (element) {
                    final pending = _pendingGestureSnapshot;
                    if (pending != null) {
                      _undo.push(pending);
                      _pendingGestureSnapshot = null;
                    }
                    _setElements([
                      for (final e in _page.elements)
                        e.id == element.id ? element : e,
                    ]);
                  },
                ),
              ),
            ),
            if (_page.elements.isEmpty) ...[
              const SizedBox(height: 14),
              _EmptyPaper(
                icon: CupertinoIcons.photo_on_rectangle,
                title: '这一页还空着',
                hint: '选几张照片，机器替你编好；\n也可以点「编排」慢慢拼。',
                actionLabel: '选照片编这一页',
                onAction: () async {
                  await _addPhoto();
                  if (mounted) setState(() => _editing = true);
                },
              ),
            ],
            const SizedBox(height: 14),
            Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(CupertinoIcons.chevron_left),
                    onPressed:
                        _pageIndex > 0 ? () => _flipTo(_pageIndex - 1) : null,
                  ),
                  Text(Folio.pageNo(_pageIndex, _book.pages.length),
                      style: TextStyle(color: p.inkWarmSecondary)),
                  IconButton(
                    icon: const Icon(CupertinoIcons.chevron_right),
                    onPressed: _pageIndex < _book.pages.length - 1
                        ? () => _flipTo(_pageIndex + 1)
                        : null,
                  ),
                  TextButton.icon(
                    onPressed: _addPageAuto,
                    icon:
                        const Icon(CupertinoIcons.photo_on_rectangle, size: 16),
                    label: const Text('加一页'),
                  ),
                  TextButton(
                    onPressed: _addBlankPage,
                    child: const Text('空白页'),
                  ),
                  IconButton(
                    tooltip: '复制或删除这一页',
                    icon: const Icon(CupertinoIcons.ellipsis),
                    onPressed: _pageMenu,
                  ),
                ]),
            if (!_editing && _book.pages.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('左右滑翻页',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.inkWarmSecondary, fontSize: 13)),
              ),
            if (_editing)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                    '${_savedOnce ? '已保存 · ' : '松手自动保存 · '}拖动移动 · 双指缩放旋转 · 双击编辑 · 长按更多 · 点空白取消',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.inkWarmSecondary, fontSize: 13)),
              ),
          ],
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ToolButton(
      {required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    return _Pressable(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: p.paperCard,
          borderRadius: BorderRadius.circular(PaperRadius.tag),
          border: Border.all(color: p.hairlineWarm, width: 0.8),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: p.terracotta),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(color: p.inkWarm, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

/// 长拼图分享：选页拼长卷，脱敏隐藏票根，导出图片。
class LongCollagePage extends StatefulWidget {
  final JournalBook book;
  const LongCollagePage({super.key, required this.book});
  @override
  State<LongCollagePage> createState() => _LongCollagePageState();
}

class _LongCollagePageState extends State<LongCollagePage> {
  late final Set<int> _selected = {
    for (var i = 0; i < widget.book.pages.length; i++) i,
  };
  bool _desensitized = true;
  bool _sharing = false;
  int get pagesCount => _selected.length;
  final _segmentKeys = <int, GlobalKey>{};

  Future<void> _share() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      // 长卷分段导出：每段 ≤4 页、恒 2 倍像素，多张一次分享，
      // 不再靠降像素硬撑单张巨图。
      final segments = longScrollSegments(pagesCount);
      final files = <XFile>[];
      for (var seg = 0; seg < segments.length; seg++) {
        final boundary = _segmentKeys[seg]?.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
        if (boundary == null) throw StateError('no boundary');
        final image = await boundary.toImage(pixelRatio: 2.0);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        if (bytes == null) throw StateError('no bytes');
        files.add(XFile.fromData(Uint8List.view(bytes.buffer),
            name: segments.length == 1
                ? '${widget.book.title}-长拼图.png'
                : '${widget.book.title}-长拼图-${seg + 1}.png',
            mimeType: 'image/png'));
      }
      await Share.shareXFiles(files, text: '《${widget.book.title}》手账长图');
    } catch (_) {
      if (mounted) _paperSnack(context, '长图没生成成功', onRetry: _share);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    final pages = [
      for (var i = 0; i < widget.book.pages.length; i++)
        if (_selected.contains(i)) (i, widget.book.pages[i]),
    ];
    return Scaffold(
      backgroundColor: p.paper,
      appBar: AppBar(
        backgroundColor: p.paper,
        elevation: 0,
        title: Text('分享长拼图',
            style: TextStyle(color: p.inkWarm, fontWeight: FontWeight.w700)),
        actions: [
          TextButton(
              onPressed: pages.isEmpty || _sharing ? null : _share,
              child: Text(_sharing ? '生成中…' : '分享长图')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Row(children: [
            Text('选要拼的页', style: TextStyle(color: p.inkWarmSecondary)),
            const Spacer(),
            TextButton(
              onPressed: () => setState(() {
                if (_selected.length == widget.book.pages.length) {
                  _selected.clear();
                } else {
                  _selected
                    ..clear()
                    ..addAll(
                        [for (var i = 0; i < widget.book.pages.length; i++) i]);
                }
              }),
              child: Text(
                  _selected.length == widget.book.pages.length ? '全不选' : '全选'),
            ),
          ]),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var i = 0; i < widget.book.pages.length; i++)
              _FilterTag(
                label: Folio.pageNo(i, widget.book.pages.length),
                seed: i,
                selected: _selected.contains(i),
                onTap: _sharing
                    ? null
                    : () => setState(() => _selected.contains(i)
                        ? _selected.remove(i)
                        : _selected.add(i)),
              ),
          ]),
          Row(children: [
            Expanded(
              child: Text('发图时配一句文案，机器替你写好。',
                  style: TextStyle(color: p.inkWarmSecondary, fontSize: 13)),
            ),
            TextButton.icon(
              onPressed: pages.isEmpty
                  ? null
                  : () async {
                      final tags = {
                        for (final (_, page) in pages)
                          ...visibleTags(page, desensitized: _desensitized),
                      }.take(4).join(' · ');
                      await Clipboard.setData(ClipboardData(
                          text:
                              '《${widget.book.title}》${pages.length} 页手账${tags.isEmpty ? '' : ' · $tags'}，慢慢编完了。'));
                      if (mounted) _paperSnack(context, '分享文案已复制');
                    },
              icon: const Icon(CupertinoIcons.doc_on_clipboard, size: 16),
              label: const Text('复制分享文案'),
            ),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('分享脱敏'),
            subtitle: Text(_desensitized
                ? '已藏 ${pages.fold(0, (n, e) => n + desensitizedHiddenCount(e.$2))} 件票根/金额'
                : '隐藏票根与金额'),
            value: _desensitized,
            onChanged:
                _sharing ? null : (v) => setState(() => _desensitized = v),
          ),
          const SizedBox(height: 6),
          Text(
              pages.isEmpty
                  ? '还没选页，点上面页码选几页再分享。'
                  : '下面就是导出长图的真预览，所见即所得。'
                      '${longScrollSegments(pages.length).length > 1 ? '页多将分 ${longScrollSegments(pages.length).length} 张图一次发出。' : ''}',
              style: TextStyle(color: p.inkWarmSecondary, fontSize: 13)),
          const SizedBox(height: 12),
          // 长卷杂志排版：刊头/双线/章节接缝/folio/tracklist 目录/明信片背尾页。
          // 分段导出：每段 ≤4 页一个 RepaintBoundary，同色段容器
          // 无缝堆叠，预览与单段时视觉一致，所见即所得。
          for (var seg = 0;
              seg < longScrollSegments(pages.length).length;
              seg++)
            RepaintBoundary(
              key: _segmentKeys.putIfAbsent(seg, GlobalKey.new),
              child: Container(
                color: paperColor(context, widget.book.style),
                padding: EdgeInsets.fromLTRB(
                    22,
                    seg == 0 ? 26 : 0,
                    22,
                    seg == longScrollSegments(pages.length).length - 1
                        ? 22
                        : 0),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (seg == 0) ...[
                        Text('TRAVEL JOURNAL · LONG SCROLL',
                            style: Folio.kickerStyle
                                .copyWith(color: p.inkWarmSecondary)),
                        const SizedBox(height: 8),
                        Text(widget.book.title,
                            style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: p.inkWarm)),
                        const SizedBox(height: 6),
                        Text(
                            '${widget.book.destination.isEmpty ? '旅行' : widget.book.destination} · ${pages.length} 页'
                            '${_desensitized ? ' · 已脱敏' : ''}',
                            style: TextStyle(color: p.inkWarmSecondary)),
                        const SizedBox(height: 12),
                        Container(height: 2.5, color: p.inkWarm),
                        const SizedBox(height: 3),
                        Container(height: 0.8, color: p.inkWarm),
                        const SizedBox(height: 18),
                      ],
                      for (final (i, page) in pages.sublist(
                          longScrollSegments(pages.length)[seg].$1,
                          longScrollSegments(pages.length)[seg].$2)) ...[
                        Row(children: [
                          Text(Folio.pageNo(i, widget.book.pages.length),
                              style: Folio.kickerStyle
                                  .copyWith(color: p.terracotta)),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Container(
                                  height: 0.8, color: p.hairlineWarm)),
                          if (page.weather != null) ...[
                            const SizedBox(width: 10),
                            Text(page.weather!,
                                style: TextStyle(
                                    fontSize: 12, color: p.inkWarmSecondary)),
                          ],
                        ]),
                        const SizedBox(height: 10),
                        JournalCanvas(
                          page: page,
                          style: widget.book.style,
                          desensitized: _desensitized,
                        ),
                        const SizedBox(height: 10),
                        // 接缝线：章节分隔虚线
                        CustomPaint(
                            painter:
                                _DashedBorderPainter(color: p.hairlineWarm),
                            size: const Size(double.infinity, 1)),
                        const SizedBox(height: 18),
                      ],
                      if (seg ==
                          longScrollSegments(pages.length).length - 1) ...[
                        // tracklist 目录
                        Text('CONTENTS',
                            style: Folio.kickerStyle
                                .copyWith(color: p.inkWarmSecondary)),
                        const SizedBox(height: 8),
                        for (final (i, page) in pages)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(children: [
                              Text('${(i + 1).toString().padLeft(2, '0')}',
                                  style: TextStyle(color: p.terracotta)),
                              const SizedBox(width: 10),
                              Expanded(
                                  child: Text(
                                      visibleTags(page,
                                                  desensitized: _desensitized)
                                              .isEmpty
                                          ? '第 ${i + 1} 页'
                                          : visibleTags(page,
                                                  desensitized: _desensitized)
                                              .join(' · '),
                                      style: TextStyle(color: p.inkWarm))),
                              Text(Folio.pageNo(i, widget.book.pages.length),
                                  style: TextStyle(
                                      fontSize: 12, color: p.inkWarmSecondary)),
                            ]),
                          ),
                        const SizedBox(height: 18),
                        // 明信片背尾页：左留言右邮票框+邮戳
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: p.paperCard,
                            borderRadius:
                                BorderRadius.circular(PaperRadius.card),
                            border:
                                Border.all(color: p.hairlineWarm, width: 0.8),
                          ),
                          child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text('这一趟，慢慢编完了。\n下次出发，再开一本。',
                                      style: TextStyle(
                                          color: p.inkWarm, height: 1.5)),
                                ),
                                Container(
                                    width: 0.8,
                                    height: 84,
                                    color: p.hairlineWarm),
                                const SizedBox(width: 14),
                                Column(children: [
                                  Container(
                                    width: 52,
                                    height: 64,
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                          color: p.hairlineWarm, width: 1),
                                      borderRadius: BorderRadius.circular(
                                          PaperRadius.tag),
                                    ),
                                    child: Icon(CupertinoIcons.placemark,
                                        color: p.vermilion),
                                  ),
                                  const SizedBox(height: 6),
                                  Transform.rotate(
                                    angle: -0.12,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: p.vermilion
                                                .withValues(alpha: 0.75),
                                            width: 1.4),
                                      ),
                                      child: Text('旅记',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: p.vermilion)),
                                    ),
                                  ),
                                ]),
                              ]),
                        ),
                      ],
                    ]),
              ),
            ),
        ],
      ),
    );
  }
}
