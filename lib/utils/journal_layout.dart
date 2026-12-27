import '../models/journal_book.dart';
import '../theme/paper_tokens.dart';

/// 可编辑模板骨架：等分 / 主次 / 对比。模板只给位置，
/// 照片进框、提示格落 tag，之后全部可拖（解空白画布恐惧）。
enum JournalTemplate { equal, hero, contrast }

extension JournalTemplateLabel on JournalTemplate {
  String get label => switch (this) {
        JournalTemplate.equal => '等分',
        JournalTemplate.hero => '主图',
        JournalTemplate.contrast => '对比',
      };
}

/// 模板槽位（归一化中心 + 宽），与元素一一对应填充。
List<({double x, double y, double w})> templateSlots(JournalTemplate t) =>
    switch (t) {
      JournalTemplate.equal => const [
          (x: 0.28, y: 0.30, w: 0.42),
          (x: 0.72, y: 0.30, w: 0.42),
          (x: 0.28, y: 0.68, w: 0.42),
          (x: 0.72, y: 0.68, w: 0.42),
        ],
      JournalTemplate.hero => const [
          (x: 0.50, y: 0.34, w: 0.82),
          (x: 0.28, y: 0.74, w: 0.40),
          (x: 0.72, y: 0.74, w: 0.40),
          (x: 0.50, y: 0.92, w: 0.60),
        ],
      JournalTemplate.contrast => const [
          (x: 0.36, y: 0.36, w: 0.62),
          (x: 0.76, y: 0.68, w: 0.36),
          (x: 0.30, y: 0.80, w: 0.44),
          (x: 0.72, y: 0.20, w: 0.34),
        ],
    };

/// 把现有元素按模板骨架落位（保留内容/类型，之后可自由拖）。
/// 元素不足时不编造；超出槽位的元素成簇排在底部。
List<CanvasElement> applyTemplate(
    List<CanvasElement> elements, JournalTemplate template) {
  final slots = templateSlots(template);
  final sorted = [...elements]..sort((a, b) {
      int rank(CanvasElement e) => switch (e.type) {
            CanvasElementType.photo => 0,
            CanvasElementType.mapCard => 1,
            CanvasElementType.text => 2,
            _ => 3,
          };
      return rank(a).compareTo(rank(b));
    });
  return [
    for (var i = 0; i < sorted.length; i++)
      if (i < slots.length)
        sorted[i].copyWith(
          x: slots[i].x,
          y: slots[i].y,
          width: slots[i].w,
          // 照片零旋转，tag/贴纸微倾斜（拼贴语法纪律）。
          rotation: sorted[i].type == CanvasElementType.photo
              ? 0
              : CollageGrammar.tiltRad(i + 1) * 0.7,
        )
      else
        sorted[i].copyWith(
          x: 0.24 + (i - slots.length) % 3 * 0.26,
          y: 0.94,
          width: 0.30,
        ),
  ];
}

/// 拼贴语法自动排布：一个视觉锚点（最大照片）、大小悬殊、
/// 相关 tag 成簇、短标签微倾斜、照片零旋转。
List<CanvasElement> arrangeCollage(List<CanvasElement> elements) {
  if (elements.isEmpty) return elements;
  final photos = elements.where((e) => e.type == CanvasElementType.photo);
  final anchorId = photos.isEmpty ? elements.first.id : photos.first.id;
  var tagIndex = 0;
  var otherIndex = 0;
  return [
    for (final e in elements)
      if (e.id == anchorId)
        e.copyWith(x: 0.48, y: 0.36, width: 0.80, rotation: 0)
      else if (e.type == CanvasElementType.tag ||
          e.type == CanvasElementType.sticker)
        e.copyWith(
          x: 0.22 + (tagIndex++) % 3 * 0.28,
          y: 0.82 + (tagIndex ~/ 4) * 0.07,
          width: 0.30,
          rotation: CollageGrammar.tiltRad(tagIndex) * 0.8,
        )
      else
        e.copyWith(
          x: otherIndex.isEven ? 0.30 : 0.70,
          y: 0.68 + (otherIndex++ ~/ 2) * 0.12,
          width: 0.42,
          rotation: e.type == CanvasElementType.photo
              ? 0
              : CollageGrammar.tiltRad(otherIndex) * 0.5,
        ),
  ];
}

/// 长卷分段：每段最多 4 页，超长卷分多张图一次分享，
/// 不靠降像素硬撑单张巨图（生成失败只有重试同一条死路）。
/// 返回 [start, end) 页区间；0 页也给一段（刊头+目录+尾页）。
List<(int, int)> longScrollSegments(int pageCount, {int perSegment = 4}) {
  if (pageCount <= 0) return const [(0, 0)];
  return [
    for (var start = 0; start < pageCount; start += perSegment)
      (start, start + perSegment > pageCount ? pageCount : start + perSegment),
  ];
}
