import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/journal_book.dart';

/// 手账本存储 + 旧攻略迁移。旧版工具已删除，迁移直读本地旧攻略
/// JSON（local_guides_v1）生成手账本，旧数据不修改、不删除，手账不丢。
class JournalBookStore {
  static const _key = 'journal_books_v1';
  static const _backupKey = 'journal_books_v1_backup';
  static const _quarantineKey = 'journal_books_v1_quarantine';
  static const _uuid = Uuid();

  /// 主库/轮换备份/隔离原文：照片孤儿清理的引用面与 fail-closed
  /// 护栏（三个都不存在＝引用不可证，整轮不删，见 PhotoVault）。
  static const knownKeys = [_key, _backupKey, _quarantineKey];

  /// 逐本容错：坏一本不连累全部；整表坏了回退上一份备份，
  /// 坏原文隔离留档，绝不让下一次保存把手账覆盖没。
  Future<List<JournalBook>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    final books = _parse(raw);
    if (books != null) return books;
    await prefs.setString(_quarantineKey, raw);
    final backup = prefs.getString(_backupKey);
    if (backup != null && backup.isNotEmpty) {
      final restored = _parse(backup);
      if (restored != null) return restored;
    }
    return [];
  }

  List<JournalBook>? _parse(String raw) {
    try {
      final list = jsonDecode(raw);
      if (list is! List) return null;
      final books = <JournalBook>[];
      for (final b in list) {
        if (b is! Map<String, dynamic>) continue;
        try {
          books.add(JournalBook.fromMap(b));
        } catch (_) {
          // 单本坏了跳过，其余照常打开。
        }
      }
      return books..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    } catch (_) {
      return null;
    }
  }

  Future<void> saveAll(List<JournalBook> books) async {
    final prefs = await SharedPreferences.getInstance();
    final previous = prefs.getString(_key);
    if (previous != null && previous.isNotEmpty) {
      await prefs.setString(_backupKey, previous);
    }
    await prefs.setString(
        _key, jsonEncode(books.map((b) => b.toMap()).toList()));
  }

  /// 备份导出：全部手账 JSON（不含照片文件本身，路径随本走）。
  Future<String> exportJson() async {
    final books = await load();
    return jsonEncode({
      'app': 'travelcraft-journal',
      'version': 1,
      'books': books.map((b) => b.toMap()).toList(),
    });
  }

  /// 备份导入：按 id 合并，新的覆盖旧的，不删本机独有的本子。
  /// 格式不对抛 FormatException，调用方提示用户，不动现有数据。
  Future<int> importJson(String raw) async {
    final decoded = jsonDecode(raw);
    final list = decoded is Map ? decoded['books'] : decoded;
    if (list is! List) throw const FormatException('not a backup');
    final incoming = <JournalBook>[];
    for (final b in list) {
      if (b is Map<String, dynamic>) {
        try {
          incoming.add(JournalBook.fromMap(b));
        } catch (_) {}
      }
    }
    if (incoming.isEmpty) throw const FormatException('empty backup');
    final books = await load();
    var applied = 0;
    for (final book in incoming) {
      final i = books.indexWhere((b) => b.id == book.id);
      if (i < 0) {
        books.insert(0, book);
        applied++;
      } else if (book.updatedAt.isAfter(books[i].updatedAt)) {
        books[i] = book;
        applied++;
      }
    }
    await saveAll(books);
    // 报真合并数，不报收到数：旧备份盖不过新数据时数字不撒谎。
    return applied;
  }

  Future<void> delete(String id) async {
    final books = await load()
      ..removeWhere((b) => b.id == id);
    await saveAll(books);
  }

  Future<void> upsert(JournalBook book) async {
    final books = await load();
    final i = books.indexWhere((b) => b.id == book.id);
    if (i >= 0) {
      books[i] = book;
    } else {
      books.insert(0, book);
    }
    await saveAll(books);
  }

  /// 迁移：每份本地旧攻略生成一本手账（封面页+日期页骨架），已迁移跳过。
  /// 返回全部手账本。只读旧 JSON，不依赖已删除的旧攻略模型/云端。
  Future<List<JournalBook>> loadOrMigrate() async {
    final books = await load();
    final migratedIds = books.map((b) => b.guideId).whereType<String>().toSet();
    var changed = false;
    for (final g in await _legacyGuides()) {
      final gid = _str(g['objectId'] ?? g['_id']) ??
          '${_str(g['title']) ?? ''}-${_str(g['startDate']) ?? ''}';
      if (migratedIds.contains(gid)) continue;
      books.add(bookFromGuideMap(g, gid));
      changed = true;
    }
    if (changed) await saveAll(books);
    books.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return books;
  }

  Future<List<Map<String, dynamic>>> _legacyGuides() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('local_guides_v1');
    if (raw == null || raw.isEmpty) return [];
    try {
      return [
        for (final g in (jsonDecode(raw) as List))
          if (g is Map<String, dynamic>) g,
      ];
    } catch (_) {
      return [];
    }
  }

  static String? _str(dynamic v) => v?.toString();

  static DateTime _date(dynamic v) {
    if (v is String) return DateTime.tryParse(v) ?? DateTime.now();
    if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
    return DateTime.now();
  }

  static JournalBook bookFromGuideMap(Map<String, dynamic> g, String guideId) {
    final destination = _str(g['destination']) ?? '';
    final rawTitle = _str(g['title']) ?? '';
    final title = rawTitle.isEmpty ? '$destination之旅' : rawTitle;
    final startDate = _date(g['startDate']);
    final endDate = _date(g['endDate']);
    final days = endDate.difference(startDate).inDays + 1;
    final cover = _str(g['coverImageUrl']) ?? '';
    return JournalBook(
      id: 'book-${_uuid.v4()}',
      title: title,
      destination: destination,
      guideId: guideId,
      updatedAt: g['updatedAt'] != null ? _date(g['updatedAt']) : startDate,
      coverSeed: title.hashCode.abs() % 6,
      pages: [
        JournalPage(id: 'page-${_uuid.v4()}', date: startDate, elements: [
          CanvasElement(
            id: 'el-${_uuid.v4()}',
            type: CanvasElementType.photo,
            content: cover,
            x: 0.5,
            y: 0.30,
            width: 0.78,
            rotation: -0.03,
            z: 1,
            colorSeed: title.hashCode.abs() % 6,
          ),
          CanvasElement(
            id: 'el-${_uuid.v4()}',
            type: CanvasElementType.text,
            content: title,
            x: 0.5,
            y: 0.62,
            width: 0.8,
            z: 2,
          ),
          CanvasElement(
            id: 'el-${_uuid.v4()}',
            type: CanvasElementType.tag,
            content: destination.isEmpty ? '旅行' : destination,
            x: 0.3,
            y: 0.8,
            width: 0.34,
            rotation: -0.06,
            z: 3,
          ),
          CanvasElement(
            id: 'el-${_uuid.v4()}',
            type: CanvasElementType.weather,
            content: '$days 天',
            x: 0.74,
            y: 0.8,
            width: 0.3,
            z: 3,
          ),
        ]),
        JournalPage(id: 'page-${_uuid.v4()}', date: startDate, elements: [
          CanvasElement(
            id: 'el-${_uuid.v4()}',
            type: CanvasElementType.mapCard,
            content: destination,
            x: 0.5,
            y: 0.3,
            width: 0.8,
            z: 1,
          ),
          CanvasElement(
            id: 'el-${_uuid.v4()}',
            type: CanvasElementType.text,
            content: '把照片和贴纸拖进来，编成这一页。',
            x: 0.5,
            y: 0.58,
            width: 0.8,
            z: 2,
          ),
        ]),
      ],
    );
  }

  /// 示例本：首次使用先看一本编好的，30 秒理解玩法，可删可改。
  static JournalBook exampleBook() {
    final now = DateTime.now();
    CanvasElement el(
            CanvasElementType t, String c, double x, double y, double w, int z,
            {double r = 0, int seed = 0}) =>
        CanvasElement(
            id: 'el-${_uuid.v4()}',
            type: t,
            content: c,
            x: x,
            y: y,
            width: w,
            rotation: r,
            z: z,
            colorSeed: seed);
    return JournalBook(
      id: 'book-${_uuid.v4()}',
      title: '示例 · 大理三日',
      destination: '大理',
      updatedAt: now,
      coverSeed: 1,
      pages: [
        JournalPage(
            id: 'page-${_uuid.v4()}',
            date: now,
            weather: '晴 · 22°',
            elements: [
              el(CanvasElementType.photo, '', 0.5, 0.34, 0.8, 1,
                  r: -0.02, seed: 1),
              el(CanvasElementType.text, '洱海边的风', 0.5, 0.68, 0.8, 2),
              el(CanvasElementType.tag, '想再去', 0.3, 0.82, 0.32, 3, r: -0.06),
              el(CanvasElementType.weather, '晴 · 22°', 0.72, 0.82, 0.34, 3),
              el(CanvasElementType.sticker, 'star', 0.84, 0.16, 0.18, 4),
            ]),
        JournalPage(id: 'page-${_uuid.v4()}', date: now, elements: [
          el(CanvasElementType.photo, '', 0.42, 0.36, 0.66, 1,
              r: 0.03, seed: 3),
          el(CanvasElementType.text, '喜洲粑粑，好吃绝了', 0.5, 0.7, 0.84, 2),
          el(CanvasElementType.tag, '好吃', 0.28, 0.84, 0.3, 3,
              r: -0.05, seed: 2),
          el(CanvasElementType.tag, '糗事', 0.62, 0.84, 0.3, 3, r: 0.04, seed: 4),
        ]),
      ],
    );
  }

  static const _lastPageKey = 'journal_last_page_v1';

  /// 记住每本上次读到的页，合上再打开还在原地。
  Future<void> rememberPage(String bookId, int index) async {
    final prefs = await SharedPreferences.getInstance();
    final map = _lastPageMap(prefs);
    map[bookId] = index;
    await prefs.setString(_lastPageKey, jsonEncode(map));
  }

  Future<int?> lastPage(String bookId) async {
    final prefs = await SharedPreferences.getInstance();
    return _lastPageMap(prefs)[bookId];
  }

  Map<String, int> _lastPageMap(SharedPreferences prefs) {
    try {
      final raw = prefs.getString(_lastPageKey);
      if (raw == null) return {};
      return {
        for (final e in (jsonDecode(raw) as Map).entries)
          '${e.key}': (e.value as num).toInt(),
      };
    } catch (_) {
      return {};
    }
  }

  static JournalBook newBook(String title, String destination) {
    final now = DateTime.now();
    return JournalBook(
      id: 'book-${_uuid.v4()}',
      title: title.isEmpty ? '新的手账' : title,
      destination: destination,
      updatedAt: now,
      coverSeed: now.millisecondsSinceEpoch % 6,
      pages: [
        JournalPage(id: 'page-${_uuid.v4()}', date: now, elements: [
          CanvasElement(
            id: 'el-${_uuid.v4()}',
            type: CanvasElementType.text,
            content: title.isEmpty ? '新的手账' : title,
            x: 0.5,
            y: 0.4,
            width: 0.8,
            z: 1,
          ),
          const CanvasElement(
            id: 'el-seed-tag',
            type: CanvasElementType.tag,
            content: '出发',
            x: 0.32,
            y: 0.56,
            width: 0.3,
            rotation: -0.06,
            z: 2,
          ),
        ]),
      ],
    );
  }
}
