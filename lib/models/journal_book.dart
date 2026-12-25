import 'dart:convert';

/// 手账本重做数据模型：编排为核心，文字弱化，tag/贴图承载信息。
/// 元素坐标归一化（0..1 相对页），长拼图与不同屏宽等比还原。
enum CanvasElementType { photo, text, tag, sticker, ticket, mapCard, weather }

class CanvasElement {
  final String id;
  final CanvasElementType type;
  final String content; // 文字/tag/贴纸符号/照片路径/票根文案
  final double x, y; // 中心点，0..1
  final double width; // 相对页宽 0..1
  final double scale;
  final double rotation; // 弧度
  final int z;
  final int colorSeed;

  const CanvasElement({
    required this.id,
    required this.type,
    required this.content,
    required this.x,
    required this.y,
    this.width = 0.4,
    this.scale = 1,
    this.rotation = 0,
    this.z = 0,
    this.colorSeed = 0,
  });

  CanvasElement copyWith({
    String? content,
    double? x,
    double? y,
    double? width,
    double? scale,
    double? rotation,
    int? z,
  }) =>
      CanvasElement(
        id: id,
        type: type,
        content: content ?? this.content,
        x: x ?? this.x,
        y: y ?? this.y,
        width: width ?? this.width,
        scale: scale ?? this.scale,
        rotation: rotation ?? this.rotation,
        z: z ?? this.z,
        colorSeed: colorSeed,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'type': type.name,
        'content': content,
        'x': x,
        'y': y,
        'width': width,
        'scale': scale,
        'rotation': rotation,
        'z': z,
        'colorSeed': colorSeed,
      };

  factory CanvasElement.fromMap(Map<String, dynamic> m) => CanvasElement(
        id: '${m['id'] ?? ''}',
        type: CanvasElementType.values.firstWhere(
          (t) => t.name == m['type'],
          orElse: () => CanvasElementType.text,
        ),
        content: '${m['content'] ?? ''}',
        x: (m['x'] as num?)?.toDouble() ?? 0.5,
        y: (m['y'] as num?)?.toDouble() ?? 0.5,
        width: (m['width'] as num?)?.toDouble() ?? 0.4,
        scale: (m['scale'] as num?)?.toDouble() ?? 1,
        rotation: (m['rotation'] as num?)?.toDouble() ?? 0,
        z: (m['z'] as num?)?.toInt() ?? 0,
        colorSeed: (m['colorSeed'] as num?)?.toInt() ?? 0,
      );
}

/// 网格吸附：接近网格点时轻吸（阈值内），不抢手。
double snapValue(double v, {double grid = 0.02, double threshold = 0.008}) {
  final snapped = (v / grid).round() * grid;
  return (v - snapped).abs() <= threshold ? snapped : v;
}

class JournalPage {
  final String id;
  final List<CanvasElement> elements;
  final DateTime? date;
  final String? weather;
  const JournalPage({
    required this.id,
    this.elements = const [],
    this.date,
    this.weather,
  });

  List<String> get tags => [
        for (final e in elements)
          if (e.type == CanvasElementType.tag) e.content,
      ];

  JournalPage copyWith({List<CanvasElement>? elements}) => JournalPage(
        id: id,
        elements: elements ?? this.elements,
        date: date,
        weather: weather,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'elements': elements.map((e) => e.toMap()).toList(),
        'date': date?.toIso8601String(),
        'weather': weather,
      };

  factory JournalPage.fromMap(Map<String, dynamic> m) => JournalPage(
        id: '${m['id'] ?? ''}',
        elements: [
          for (final e in (m['elements'] as List? ?? []))
            if (e is Map<String, dynamic>) CanvasElement.fromMap(e),
        ],
        date: DateTime.tryParse('${m['date']}'),
        weather: m['weather'] as String?,
      );
}

enum JournalBookStyle { collage, magazine, sticker }

extension JournalBookStyleLabel on JournalBookStyle {
  String get label => switch (this) {
        JournalBookStyle.collage => '纸质拼贴',
        JournalBookStyle.magazine => '极简杂志',
        JournalBookStyle.sticker => '可爱贴纸',
      };
}

class JournalBook {
  final String id;
  final String title;
  final String destination;
  final String? guideId; // 旧攻略关联，迁移不丢数据
  final JournalBookStyle style;
  final List<JournalPage> pages;
  final DateTime updatedAt;
  final int coverSeed;

  const JournalBook({
    required this.id,
    required this.title,
    required this.destination,
    this.guideId,
    this.style = JournalBookStyle.collage,
    this.pages = const [],
    required this.updatedAt,
    this.coverSeed = 0,
  });

  List<String> get allTags => {for (final p in pages) ...p.tags}.toList();

  JournalBook copyWith({
    String? title,
    JournalBookStyle? style,
    List<JournalPage>? pages,
    DateTime? updatedAt,
  }) =>
      JournalBook(
        id: id,
        title: title ?? this.title,
        destination: destination,
        guideId: guideId,
        style: style ?? this.style,
        pages: pages ?? this.pages,
        updatedAt: updatedAt ?? this.updatedAt,
        coverSeed: coverSeed,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'destination': destination,
        'guideId': guideId,
        'style': style.name,
        'pages': pages.map((p) => p.toMap()).toList(),
        'updatedAt': updatedAt.toIso8601String(),
        'coverSeed': coverSeed,
      };

  factory JournalBook.fromMap(Map<String, dynamic> m) => JournalBook(
        id: '${m['id'] ?? ''}',
        title: '${m['title'] ?? ''}',
        destination: '${m['destination'] ?? ''}',
        guideId: m['guideId'] as String?,
        style: JournalBookStyle.values.firstWhere(
          (s) => s.name == m['style'],
          orElse: () => JournalBookStyle.collage,
        ),
        pages: [
          for (final p in (m['pages'] as List? ?? []))
            if (p is Map<String, dynamic>) JournalPage.fromMap(p),
        ],
        updatedAt: DateTime.tryParse('${m['updatedAt']}') ?? DateTime.now(),
        coverSeed: (m['coverSeed'] as num?)?.toInt() ?? 0,
      );

  String encode() => jsonEncode(toMap());
}

/// 操作级撤销栈：快照为页元素 JSON，撤销/重做成对。
class UndoStack {
  final List<String> _undo = [];
  final List<String> _redo = [];
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  void push(String snapshot) {
    _undo.add(snapshot);
    if (_undo.length > 50) _undo.removeAt(0);
    _redo.clear();
  }

  String? undo(String current) {
    if (_undo.isEmpty) return null;
    _redo.add(current);
    return _undo.removeLast();
  }

  String? redo(String current) {
    if (_redo.isEmpty) return null;
    _undo.add(current);
    return _redo.removeLast();
  }
}

String encodeElements(List<CanvasElement> elements) =>
    jsonEncode(elements.map((e) => e.toMap()).toList());

List<CanvasElement> decodeElements(String raw) => [
      for (final e in (jsonDecode(raw) as List))
        if (e is Map<String, dynamic>) CanvasElement.fromMap(e),
    ];

/// 素材 tag 推断：关键词命中，系统判断不留用户。
List<String> inferTags(String text) {
  const rules = {
    '糗事': ['迷路', '走错', '摔', '忘带', '糗'],
    '踩坑': ['坑', '贵', '排队', '等了', '难吃'],
    '好吃': ['好吃', '美味', '必吃', '绝了'],
    '想再去': ['再去', '下次', '念念不忘'],
    '看海': ['海', '沙滩', '日落'],
    '住宿': ['酒店', '民宿', '住'],
  };
  return [
    for (final entry in rules.entries)
      if (entry.value.any(text.contains)) entry.key,
  ];
}
