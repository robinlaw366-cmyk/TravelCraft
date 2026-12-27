import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/journal_book.dart';
import 'package:travelcraft/utils/money_mask.dart';

void main() {
  group('脱敏统一口径：阿拉伯+中文数字金额都藏', () {
    test('阿拉伯金额命中', () {
      for (final s in ['人均 ¥380', '¥380', '380元', '380块', '12.5元']) {
        expect(hasMoneyContent(s), isTrue, reason: s);
      }
    });

    test('中文数字金额命中（2.12 前全漏）', () {
      for (final s in [
        '三百元',
        '一千二',
        '人均三百',
        '五十块',
        '两千五百块',
        '两千五',
        '¥三百',
        '总共花了不少',
        '花了三百',
      ]) {
        expect(hasMoneyContent(s), isTrue, reason: s);
      }
    });

    test('非金额不误藏', () {
      for (final s in [
        '洱海边的风',
        '排队两小时',
        '三个人',
        '十月出发',
        '第二天',
        '三百人排队',
        '一百个台阶'
      ]) {
        expect(hasMoneyContent(s), isFalse, reason: s);
      }
    });

    test('计数：票根+金额元素，目录 tag 同步过滤', () {
      const page = JournalPage(id: 'p1', elements: [
        CanvasElement(
            id: 'e1',
            type: CanvasElementType.ticket,
            content: '动车票',
            x: .5,
            y: .3),
        CanvasElement(
            id: 'e2',
            type: CanvasElementType.text,
            content: '三百元',
            x: .5,
            y: .5),
        CanvasElement(
            id: 'e3',
            type: CanvasElementType.tag,
            content: '人均一千二',
            x: .3,
            y: .8),
        CanvasElement(
            id: 'e4', type: CanvasElementType.tag, content: '好吃', x: .6, y: .8),
      ]);
      expect(desensitizedHiddenCount(page), 3);
      expect(visibleTags(page, desensitized: true), ['好吃']);
      expect(visibleTags(page, desensitized: false), ['人均一千二', '好吃']);
    });
  });
}
