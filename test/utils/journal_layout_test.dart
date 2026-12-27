import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/journal_book.dart';
import 'package:travelcraft/utils/journal_layout.dart';

CanvasElement el(String id, CanvasElementType type) =>
    CanvasElement(id: id, type: type, content: id, x: .5, y: .5);

void main() {
  test('模板落位保留内容且照片零旋转', () {
    final out = applyTemplate([
      el('t', CanvasElementType.tag),
      el('p', CanvasElementType.photo),
    ], JournalTemplate.hero);
    expect(out.first.id, 'p');
    expect(out.first.rotation, 0);
    expect(out.first.width, .82);
    expect(out.length, 2);
  });
  test('拼贴排布锚点最大、tag 成簇', () {
    final out = arrangeCollage([
      el('p', CanvasElementType.photo),
      el('a', CanvasElementType.tag),
      el('b', CanvasElementType.tag),
    ]);
    expect(out.first.width, .80);
    expect(out[1].y, greaterThan(.75));
    expect(out[2].x, greaterThan(out[1].x));
  });
  test('长卷分段每段 ≤4 页、覆盖全部页', () {
    expect(longScrollSegments(0), [(0, 0)]);
    expect(longScrollSegments(1), [(0, 1)]);
    expect(longScrollSegments(4), [(0, 4)]);
    expect(longScrollSegments(9), [(0, 4), (4, 8), (8, 9)]);
    for (final (a, b) in longScrollSegments(30)) {
      expect(b - a, lessThanOrEqualTo(4));
    }
  });
}
