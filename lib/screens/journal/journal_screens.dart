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
    final recentPages = <(JournalBook, JournalPage)>[
      for (final b in _books)
        for (final p in b.pages) (b, p),
    ].take(8).toList();
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
          children: [
            Row(children: [
              Expanded(
                child: Text('手账本',
                    style: TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                        color: t.ink)),
              ),
              FilledButton.tonalIcon(
                onPressed: _newBook,
                icon: const Icon(CupertinoIcons.add, size: 18),
                label: const Text('新本子'),
              ),
            ]),
            const SizedBox(height: 6),
            Text('翻一翻最近几页，或者打开一本慢慢编。', style: TextStyle(color: t.inkSecondary)),
            const SizedBox(height: 20),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 80),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_books.isEmpty)
              _EmptyBooks(onNew: _newBook)
            else ...[
              Text('最近几页',
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w700, color: t.ink)),
              const SizedBox(height: 12),
              SizedBox(
                height: 210,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: recentPages.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (_, i) {
                    final (book, page) = recentPages[i];
                    return GestureDetector(
                      onTap: () => _open(book),
                      child: SizedBox(
                        width: 158,
                        child: JournalCanvas(page: page, style: book.style),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              Text('我的本子',
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w700, color: t.ink)),
              const SizedBox(height: 12),
              for (final book in _books)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _BookRow(book: book, onTap: () => _open(book)),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyBooks extends StatelessWidget {
  final VoidCallback onNew;
  const _EmptyBooks({required this.onNew});
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(top: 70),
      child: Column(children: [
        Icon(CupertinoIcons.book, size: 54, color: t.inkHint),
        const SizedBox(height: 14),
        Text('还没有手账本',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w700, color: t.ink)),
        const SizedBox(height: 6),
        Text('建一本，把照片、tag 和贴纸编进去。', style: TextStyle(color: t.inkSecondary)),
        const SizedBox(height: 18),
        FilledButton(onPressed: onNew, child: const Text('建第一本')),
      ]),
    );
  }
}

class _BookRow extends StatelessWidget {
  final JournalBook book;
  final VoidCallback onTap;
  const _BookRow({required this.book, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            SizedBox(
              width: 62,
              child: book.pages.isEmpty
                  ? const SizedBox(height: 82)
                  : JournalCanvas(page: book.pages.first, style: book.style),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(book.title,
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: t.ink)),
                  const SizedBox(height: 4),
                  Text(
                      '${book.destination.isEmpty ? '旅行' : book.destination} · ${book.pages.length} 页',
                      style: TextStyle(color: t.inkSecondary)),
                  if (book.allTags.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(spacing: 6, children: [
                      for (final tag in book.allTags.take(4))
                        Chip(
                          label: Text('#$tag'),
                        ),
                    ]),
                  ],
                ],
              ),
            ),
            Icon(CupertinoIcons.chevron_right, color: t.inkHint),
          ]),
        ),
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
