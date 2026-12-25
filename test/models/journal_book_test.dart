import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:travelcraft/models/journal_book.dart';
import 'package:travelcraft/services/journal_book_store.dart';

void main() {
  test('元素坐标归一化序列化往返', () {
    const e = CanvasElement(
      id: 'a',
      type: CanvasElementType.tag,
      content: '糗事',
      x: 0.3,
      y: 0.7,
      rotation: -0.05,
      z: 3,
    );
    final back = decodeElements(encodeElements([e])).single;
    expect(back.content, '糗事');
    expect(back.x, 0.3);
    expect(back.z, 3);
  });

  test('吸附只在阈值内轻吸', () {
    expect(snapValue(0.503), closeTo(0.5, 0.001));
    expect(snapValue(0.53), 0.53);
  });

  test('撤销重做成对', () {
    final stack = UndoStack();
    stack.push('v1');
    expect(stack.undo('v2'), 'v1');
    expect(stack.redo('v1'), 'v2');
  });

  test('素材 tag 推断', () {
    expect(inferTags('喜洲粑粑好吃绝了'), contains('好吃'));
    expect(inferTags('排队等了好久真坑'), containsAll(['踩坑']));
  });

  test('旧攻略迁移生成手账且不重复', () async {
    SharedPreferences.setMockInitialValues({
      'local_guides_v1': jsonEncode([
        {
          'objectId': 'g1',
          'title': '大理三日',
          'destination': '大理',
          'startDate': '2026-12-20T00:00:00.000',
          'endDate': '2026-12-22T00:00:00.000',
          'ownerId': 'me',
        }
      ]),
    });
    final store = JournalBookStore();
    final first = await store.loadOrMigrate();
    expect(first.length, 1);
    expect(first.single.guideId, 'g1');
    expect(first.single.pages.length, 2);
    expect(first.single.allTags, contains('大理'));
    final second = await store.loadOrMigrate();
    expect(second.length, 1);
    // 旧数据原样保留，不被迁移删除。
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('local_guides_v1'), contains('大理三日'));
  });
}
