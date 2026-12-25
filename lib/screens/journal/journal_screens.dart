import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../models/journal_book.dart';
import '../../providers/guide_provider.dart';
import '../../services/fragment_store.dart';
import '../../services/journal_book_store.dart';
import '../../theme/app_tokens.dart';
import '../../theme/motion_tokens.dart';
import '../../theme/paper_tokens.dart';
import 'journal_canvas.dart';

const _uuid = Uuid();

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
    final guides = context.read<GuideProvider>().guides;
    final books = await JournalBookStore().loadOrMigrate(guides);
    if (!mounted) return;
    setState(() {
      _books = books;
      _loading = false;
    });
  }

  Future<void> _newBook() async {
    final controller = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('新的手账本'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: '比如：大理三日'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('取消')),
          TextButton(
              onPressed: () => Navigator.pop(c, controller.text.trim()),
              child: const Text('创建')),
        ],
      ),
    );
    if (title == null) return;
    final book = JournalBookStore.newBook(title, '');
    await JournalBookStore().upsert(book);
    if (!mounted) return;
    setState(() => _books = [book, ..._books]);
    _open(book);
  }

  Future<void> _open(JournalBook book) async {
    final updated = await Navigator.of(context).push<JournalBook>(
      MaterialPageRoute(builder: (_) => JournalBookPage(book: book)),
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
    final recentPages = <(JournalBook, JournalPage)>[
      for (final b in _books)
        for (final pg in b.pages) (b, pg),
    ].take(8).toList();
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
            const SizedBox(height: 32),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_books.isEmpty)
              _EmptyBooks(onNew: _newBook)
            else ...[
              _ShelfSectionTitle(title: '最近几页', folio: 'RECENT PAGES'),
              const SizedBox(height: 16),
              SizedBox(
                height: 232,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  itemCount: recentPages.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 18),
                  itemBuilder: (_, i) {
                    final (book, page) = recentPages[i];
                    return _StaggerIn(
                      index: i,
                      child: _PolaroidPage(
                        book: book,
                        page: page,
                        index: i,
                        total: recentPages.length,
                        onTap: () => _open(book),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 40),
              _ShelfSectionTitle(title: '我的本子', folio: 'THE SHELF'),
              const SizedBox(height: 16),
              for (var i = 0; i < _books.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: _StaggerIn(
                    index: i,
                    child: _BookRow(
                        book: _books[i],
                        index: i,
                        onTap: () => _open(_books[i])),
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
  final VoidCallback onTap;
  final Widget child;
  const _Pressable({required this.onTap, required this.child});
  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final reduced = MotionTokens.reduced(context);
    return GestureDetector(
      onTap: widget.onTap,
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
    return _Pressable(
      onTap: onTap,
      child: Transform.rotate(
        angle: CollageGrammar.tiltRad(index + 1) * 0.6,
        child: SizedBox(
          width: 168,
          child: Stack(clipBehavior: Clip.none, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(CollageGrammar.polaroidSide,
                  CollageGrammar.polaroidSide, CollageGrammar.polaroidSide, 6),
              decoration: BoxDecoration(
                color: p.polaroid,
                borderRadius: BorderRadius.circular(PaperRadius.polaroid),
                border: Border.all(color: p.hairlineWarm, width: 0.8),
              ),
              child: Column(children: [
                SizedBox(
                    height: 168,
                    child: JournalCanvas(page: page, style: book.style)),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(
                    child: Text(book.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: p.inkWarm)),
                  ),
                  Text(Folio.pageNo(index, total),
                      style:
                          TextStyle(fontSize: 11, color: p.inkWarmSecondary)),
                ]),
              ]),
            ),
            Positioned(top: -8, left: 52, child: _Tape(seed: index, width: 64)),
          ]),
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
  final VoidCallback onNew;
  const _EmptyBooks({required this.onNew});
  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    return Padding(
      padding: const EdgeInsets.only(top: 70),
      child: Column(children: [
        Icon(CupertinoIcons.book, size: 54, color: p.inkWarmSecondary),
        const SizedBox(height: 14),
        Text('还没有手账本',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w700, color: p.inkWarm)),
        const SizedBox(height: 6),
        Text('建一本，把照片、tag 和贴纸编进去。',
            style: TextStyle(color: p.inkWarmSecondary)),
        const SizedBox(height: 18),
        FilledButton(onPressed: onNew, child: const Text('建第一本')),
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
  const _BookRow(
      {required this.book, required this.index, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final p = context.paper;
    final updated =
        '${book.updatedAt.month.toString().padLeft(2, '0')}.${book.updatedAt.day.toString().padLeft(2, '0')}';
    return _Pressable(
      onTap: onTap,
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
                child: book.pages.isEmpty
                    ? Container(color: p.paperDeep)
                    : JournalCanvas(page: book.pages.first, style: book.style),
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
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Icon(CupertinoIcons.chevron_right,
                size: 18, color: p.inkWarmSecondary),
          ),
        ]),
      ),
    );
  }
}

/// 素材页：随手记 + tag 筛选，一键编入最近一页。
class MaterialsPage extends StatefulWidget {
  const MaterialsPage({super.key});
  @override
  State<MaterialsPage> createState() => _MaterialsPageState();
}

class _MaterialsPageState extends State<MaterialsPage> {
  List<Fragment> _fragments = [];
  String? _filterTag;
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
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
    await _load();
  }

  Future<void> _weaveIn(Fragment f) async {
    final store = JournalBookStore();
    final books = await store.load();
    if (!mounted) return;
    if (books.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('先建一本手账，再把素材编进去')));
      return;
    }
    final book = books.first;
    final tags = inferTags(f.text);
    final page = book.pages.isEmpty
        ? JournalPage(id: 'page-${_uuid.v4()}')
        : book.pages.last;
    final elements = [
      ...page.elements,
      CanvasElement(
        id: 'el-${_uuid.v4()}',
        type: CanvasElementType.text,
        content: f.text,
        x: 0.5,
        y: 0.62,
        width: 0.76,
        z: page.elements.length + 1,
      ),
      for (var i = 0; i < tags.length; i++)
        CanvasElement(
          id: 'el-${_uuid.v4()}',
          type: CanvasElementType.tag,
          content: tags[i],
          x: 0.3 + i * 0.24,
          y: 0.78,
          width: 0.3,
          rotation: -0.05,
          z: page.elements.length + 2 + i,
        ),
    ];
    final pages = book.pages.isEmpty
        ? [page.copyWith(elements: elements)]
        : [
            for (final p in book.pages)
              p.id == page.id ? p.copyWith(elements: elements) : p,
          ];
    await store.upsert(book.copyWith(pages: pages, updatedAt: DateTime.now()));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('已编入《${book.title}》最近一页')));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final allTags = {
      for (final f in _fragments) ...inferTags(f.text),
    }.toList();
    final shown = _filterTag == null
        ? _fragments
        : _fragments
            .where((f) => inferTags(f.text).contains(_filterTag))
            .toList();
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
          children: [
            Text('素材',
                style: TextStyle(
                    fontSize: 34, fontWeight: FontWeight.w700, color: t.ink)),
            const SizedBox(height: 6),
            Text('随手记一句，tag 机器来贴，事后编进页里。',
                style: TextStyle(color: t.inkSecondary)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  decoration: const InputDecoration(
                    hintText: '比如：喜洲粑粑好吃绝了',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _add(),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(onPressed: _add, child: const Text('记下')),
            ]),
            if (allTags.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(spacing: 8, children: [
                ChoiceChip(
                  label: const Text('全部'),
                  selected: _filterTag == null,
                  onSelected: (_) => setState(() => _filterTag = null),
                ),
                for (final tag in allTags)
                  ChoiceChip(
                    label: Text('#$tag'),
                    selected: _filterTag == tag,
                    onSelected: (_) => setState(
                        () => _filterTag = _filterTag == tag ? null : tag),
                  ),
              ]),
            ],
            const SizedBox(height: 16),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 50),
                child: Text('还没有素材，先记一句吧。',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: t.inkSecondary)),
              ),
            for (final f in shown)
              Card(
                color: t.card,
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text(f.text, style: TextStyle(color: t.ink)),
                  subtitle: inferTags(f.text).isEmpty
                      ? null
                      : Text(inferTags(f.text).map((e) => '#$e').join('  ')),
                  trailing: TextButton(
                    onPressed: () => _weaveIn(f),
                    child: const Text('编入页'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 一本手账：翻页阅读 + 自由拼贴编辑 + 长拼图分享。
class JournalBookPage extends StatefulWidget {
  final JournalBook book;
  const JournalBookPage({super.key, required this.book});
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

  JournalPage get _page => _book.pages[_pageIndex];

  @override
  void initState() {
    super.initState();
    _book = widget.book.pages.isEmpty
        ? widget.book.copyWith(pages: [JournalPage(id: 'page-${_uuid.v4()}')])
        : widget.book;
  }

  Future<void> _persist() async {
    _book = _book.copyWith(updatedAt: DateTime.now());
    await JournalBookStore().upsert(_book);
  }

  void _setElements(List<CanvasElement> elements, {bool snapshot = false}) {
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
    _setElements([
      ..._page.elements,
      CanvasElement(
        id: 'el-${_uuid.v4()}',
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
    _persist();
  }

  Future<void> _addPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked != null) {
      _addElement(CanvasElementType.photo, picked.path, width: 0.66);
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
  }

  void _moveLayer(int delta) {
    final id = _selectedId;
    if (id == null) return;
    _setElements([
      for (final e in _page.elements)
        e.id == id ? e.copyWith(z: e.z + delta) : e,
    ], snapshot: true);
    _persist();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_book);
      },
      child: Scaffold(
        backgroundColor: t.background,
        appBar: AppBar(
          backgroundColor: t.background,
          elevation: 0,
          leading: IconButton(
            icon: Icon(CupertinoIcons.chevron_left, color: t.ink),
            onPressed: () => Navigator.of(context).pop(_book),
          ),
          title: Text(_book.title,
              style: TextStyle(color: t.ink, fontWeight: FontWeight.w700)),
          actions: [
            IconButton(
              tooltip: '长拼图分享',
              icon: Icon(CupertinoIcons.share, color: t.ink),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => LongCollagePage(book: _book)),
              ),
            ),
            TextButton(
              onPressed: () => setState(() {
                _editing = !_editing;
                _selectedId = null;
                if (!_editing) _persist();
              }),
              child: Text(_editing ? '完成' : '编排'),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            JournalCanvas(
              page: _page,
              style: _book.style,
              editing: _editing,
              selectedId: _selectedId,
              snapEnabled: _snap,
              onSelect: (id) => setState(() => _selectedId = id),
              onGestureStart: () => _undo.push(encodeElements(_page.elements)),
              onChanged: (element) {
                _setElements([
                  for (final e in _page.elements)
                    e.id == element.id ? element : e,
                ]);
              },
            ),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(
                icon: const Icon(CupertinoIcons.chevron_left),
                onPressed: _pageIndex > 0
                    ? () => setState(() {
                          _pageIndex--;
                          _selectedId = null;
                        })
                    : null,
              ),
              Text('${_pageIndex + 1} / ${_book.pages.length}',
                  style: TextStyle(color: t.inkSecondary)),
              IconButton(
                icon: const Icon(CupertinoIcons.chevron_right),
                onPressed: _pageIndex < _book.pages.length - 1
                    ? () => setState(() {
                          _pageIndex++;
                          _selectedId = null;
                        })
                    : null,
              ),
              TextButton.icon(
                onPressed: () {
                  setState(() {
                    _book = _book.copyWith(pages: [
                      ..._book.pages,
                      JournalPage(
                          id: 'page-${_uuid.v4()}', date: DateTime.now()),
                    ]);
                    _pageIndex = _book.pages.length - 1;
                  });
                  _persist();
                },
                icon: const Icon(CupertinoIcons.add, size: 16),
                label: const Text('加一页'),
              ),
            ]),
            if (_editing) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final style in JournalBookStyle.values)
                  ChoiceChip(
                    label: Text(style.label),
                    selected: _book.style == style,
                    onSelected: (_) {
                      setState(() => _book = _book.copyWith(style: style));
                      _persist();
                    },
                  ),
                FilterChip(
                  label: const Text('吸附'),
                  selected: _snap,
                  onSelected: (v) => setState(() => _snap = v),
                ),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                _ToolButton(
                    icon: CupertinoIcons.photo, label: '照片', onTap: _addPhoto),
                _ToolButton(
                    icon: CupertinoIcons.textformat,
                    label: '文字',
                    onTap: _addText),
                for (final tag in ['糗事', '踩坑', '好吃', '想再去'])
                  _ToolButton(
                    icon: CupertinoIcons.tag,
                    label: tag,
                    onTap: () =>
                        _addElement(CanvasElementType.tag, tag, width: 0.32),
                  ),
                for (final sticker in ['★', '●', '✿'])
                  _ToolButton(
                    icon: CupertinoIcons.star,
                    label: '贴纸$sticker',
                    onTap: () => _addElement(CanvasElementType.sticker, sticker,
                        width: 0.2),
                  ),
                _ToolButton(
                  icon: CupertinoIcons.ticket,
                  label: '票根',
                  onTap: () => _addElement(
                      CanvasElementType.ticket, '票根 · 留个纪念',
                      width: 0.56),
                ),
                _ToolButton(
                  icon: CupertinoIcons.placemark,
                  label: '地图',
                  onTap: () => _addElement(CanvasElementType.mapCard,
                      _book.destination.isEmpty ? '这里' : _book.destination,
                      width: 0.62),
                ),
                _ToolButton(
                  icon: CupertinoIcons.sun_max,
                  label: '天气',
                  onTap: () => _addElement(CanvasElementType.weather, '晴 · 22°',
                      width: 0.36),
                ),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                IconButton(
                  tooltip: '撤销',
                  icon: const Icon(CupertinoIcons.arrow_uturn_left),
                  onPressed: _undo.canUndo
                      ? () {
                          final prev =
                              _undo.undo(encodeElements(_page.elements));
                          if (prev != null) {
                            _setElements(decodeElements(prev));
                            _persist();
                          }
                        }
                      : null,
                ),
                IconButton(
                  tooltip: '重做',
                  icon: const Icon(CupertinoIcons.arrow_uturn_right),
                  onPressed: _undo.canRedo
                      ? () {
                          final next =
                              _undo.redo(encodeElements(_page.elements));
                          if (next != null) {
                            _setElements(decodeElements(next));
                            _persist();
                          }
                        }
                      : null,
                ),
                IconButton(
                  tooltip: '上移一层',
                  icon: const Icon(CupertinoIcons.arrow_up),
                  onPressed: _selectedId == null ? null : () => _moveLayer(1),
                ),
                IconButton(
                  tooltip: '下移一层',
                  icon: const Icon(CupertinoIcons.arrow_down),
                  onPressed: _selectedId == null ? null : () => _moveLayer(-1),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: _selectedId == null ? null : _deleteSelected,
                  icon: const Icon(CupertinoIcons.trash, size: 18),
                  label: const Text('删掉选中'),
                ),
              ]),
              Text('拖动移动，双指缩放旋转；删错了撤销就能回来。',
                  style: TextStyle(color: t.inkHint, fontSize: 13)),
            ],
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
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 17),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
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
  final _boundaryKey = GlobalKey();

  Future<void> _share() async {
    final boundary = _boundaryKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (boundary == null) return;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) return;
    await Share.shareXFiles([
      XFile.fromData(Uint8List.view(bytes.buffer),
          name: '${widget.book.title}-长拼图.png', mimeType: 'image/png'),
    ], text: '《${widget.book.title}》手账长图');
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final pages = [
      for (var i = 0; i < widget.book.pages.length; i++)
        if (_selected.contains(i)) widget.book.pages[i],
    ];
    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        backgroundColor: t.background,
        elevation: 0,
        title: Text('长拼图',
            style: TextStyle(color: t.ink, fontWeight: FontWeight.w700)),
        actions: [
          TextButton(
              onPressed: pages.isEmpty ? null : _share,
              child: const Text('分享长图')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Wrap(spacing: 8, children: [
            for (var i = 0; i < widget.book.pages.length; i++)
              FilterChip(
                label: Text('第 ${i + 1} 页'),
                selected: _selected.contains(i),
                onSelected: (v) =>
                    setState(() => v ? _selected.add(i) : _selected.remove(i)),
              ),
          ]),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('分享脱敏'),
            subtitle: const Text('隐藏票根与金额'),
            value: _desensitized,
            onChanged: (v) => setState(() => _desensitized = v),
          ),
          const SizedBox(height: 10),
          RepaintBoundary(
            key: _boundaryKey,
            child: Container(
              color: paperColor(context, widget.book.style),
              padding: const EdgeInsets.all(14),
              child: Column(children: [
                Text(widget.book.title,
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: t.ink)),
                const SizedBox(height: 12),
                for (final page in pages) ...[
                  JournalCanvas(
                    page: page,
                    style: widget.book.style,
                    desensitized: _desensitized,
                  ),
                  const SizedBox(height: 14),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
