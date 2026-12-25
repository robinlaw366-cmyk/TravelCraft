import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/guide.dart';
import '../models/journal_book.dart';

/// 手账本存储 + 旧攻略迁移：旧数据原样保留，只生成关联手账本。
class JournalBookStore {
  static const _key = 'journal_books_v1';
  static const _uuid = Uuid();

  Future<List<JournalBook>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      return [
        for (final b in (jsonDecode(raw) as List))
          if (b is Map<String, dynamic>) JournalBook.fromMap(b),
      ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    } catch (_) {
      return [];
    }
  }

  Future<void> saveAll(List<JournalBook> books) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key, jsonEncode(books.map((b) => b.toMap()).toList()));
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

  /// 迁移：每份旧攻略生成一本手账（封面页+日期页骨架），已迁移跳过。
  /// 返回全部手账本。旧攻略数据不修改、不删除。
  Future<List<JournalBook>> loadOrMigrate(List<Guide> guides) async {
    final books = await load();
    final migratedIds = books.map((b) => b.guideId).whereType<String>().toSet();
    var changed = false;
    for (final g in guides) {
      final gid = g.objectId ?? '${g.title}-${g.startDate}';
      if (migratedIds.contains(gid)) continue;
      books.add(bookFromGuide(g, gid));
      changed = true;
    }
    if (changed) await saveAll(books);
    books.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return books;
  }

  static JournalBook bookFromGuide(Guide g, String guideId) {
    final title = g.title.isEmpty ? '${g.destination}之旅' : g.title;
    return JournalBook(
      id: 'book-${_uuid.v4()}',
      title: title,
      destination: g.destination,
      guideId: guideId,
      updatedAt: g.updatedAt ?? g.startDate,
      coverSeed: title.hashCode.abs() % 6,
      pages: [
        JournalPage(id: 'page-${_uuid.v4()}', date: g.startDate, elements: [
          CanvasElement(
            id: 'el-${_uuid.v4()}',
            type: CanvasElementType.photo,
            content: g.coverImageUrl ?? '',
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
            content: g.destination.isEmpty ? '旅行' : g.destination,
            x: 0.3,
            y: 0.8,
            width: 0.34,
            rotation: -0.06,
            z: 3,
          ),
          CanvasElement(
            id: 'el-${_uuid.v4()}',
            type: CanvasElementType.weather,
            content: '${g.days} 天',
            x: 0.74,
            y: 0.8,
            width: 0.3,
            z: 3,
          ),
        ]),
        JournalPage(id: 'page-${_uuid.v4()}', date: g.startDate, elements: [
          CanvasElement(
            id: 'el-${_uuid.v4()}',
            type: CanvasElementType.mapCard,
            content: g.destination,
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
