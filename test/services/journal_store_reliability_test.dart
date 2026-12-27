import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelcraft/models/journal_book.dart';
import 'package:travelcraft/services/journal_book_store.dart';

JournalBook _book(String id, String title, DateTime at) => JournalBook(
      id: id,
      title: title,
      destination: '',
      updatedAt: at,
      pages: const [JournalPage(id: 'p1')],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('整表损坏回退备份且坏原文隔离', () async {
    final good = jsonEncode([_book('b1', '大理', DateTime(2026)).toMap()]);
    SharedPreferences.setMockInitialValues({
      'journal_books_v1': '{坏掉的JSON',
      'journal_books_v1_backup': good,
    });
    final books = await JournalBookStore().load();
    expect(books.single.title, '大理');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('journal_books_v1_quarantine'), '{坏掉的JSON');
  });

  test('单本损坏不连累其余', () async {
    SharedPreferences.setMockInitialValues({
      'journal_books_v1': jsonEncode([
        _book('b1', '好的', DateTime(2026)).toMap(),
        {'id': 123, 'pages': '不是列表'},
        '不是对象',
      ]),
    });
    final books = await JournalBookStore().load();
    expect(books.map((b) => b.title), contains('好的'));
  });

  test('保存轮换备份', () async {
    SharedPreferences.setMockInitialValues({});
    final store = JournalBookStore();
    await store.saveAll([_book('b1', '第一版', DateTime(2026))]);
    await store.saveAll([_book('b1', '第二版', DateTime(2026, 2))]);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('journal_books_v1_backup'), contains('第一版'));
    expect(prefs.getString('journal_books_v1'), contains('第二版'));
  });

  test('备份导入合并：新覆盖旧、不删独有、坏格式抛错不动数据', () async {
    SharedPreferences.setMockInitialValues({});
    final store = JournalBookStore();
    await store.saveAll([
      _book('b1', '旧名', DateTime(2026)),
      _book('mine', '独有', DateTime(2026)),
    ]);
    final backup = jsonEncode({
      'app': 'travelcraft-journal',
      'books': [
        _book('b1', '新名', DateTime(2026, 3)).toMap(),
        _book('b2', '新本', DateTime(2026, 3)).toMap(),
      ],
    });
    expect(await store.importJson(backup), 2);
    final titles = (await store.load()).map((b) => b.title).toSet();
    expect(titles, {'新名', '独有', '新本'});
    await expectLater(store.importJson('随便一段话'), throwsFormatException);
    expect((await store.load()).length, 3);
  });

  test('导入旧备份盖不过新数据时计数为 0，不撒谎', () async {
    SharedPreferences.setMockInitialValues({});
    final store = JournalBookStore();
    await store.saveAll([_book('b1', '新版', DateTime(2026, 6))]);
    final stale = jsonEncode({
      'books': [_book('b1', '旧版', DateTime(2026)).toMap()],
    });
    expect(await store.importJson(stale), 0);
    expect((await store.load()).single.title, '新版');
  });
}
