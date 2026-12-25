import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// 碎片收件箱：随手记的地点/灵感碎片，本机持久化。
/// 一键转入攻略生成卡片后从收件箱移除（页面层处理）。
class Fragment {
  final String id;
  final String text;
  final DateTime createdAt;

  const Fragment(
      {required this.id, required this.text, required this.createdAt});

  factory Fragment.fromMap(Map<String, dynamic> map) => Fragment(
        id: '${map['id'] ?? ''}',
        text: '${map['text'] ?? ''}',
        createdAt:
            DateTime.tryParse('${map['createdAt'] ?? ''}') ?? DateTime.now(),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'text': text,
        'createdAt': createdAt.toIso8601String(),
      };
}

class FragmentStore {
  static const _key = 'fragments_v1';
  static const _uuid = Uuid();

  Future<List<Fragment>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = (jsonDecode(raw) as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(Fragment.fromMap)
          .where((f) => f.text.isNotEmpty)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<void> _save(List<Fragment> fragments) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key, jsonEncode(fragments.map((f) => f.toMap()).toList()));
  }

  /// 新增碎片；空文本返回 null 不保存。
  Future<Fragment?> add(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    final fragment = Fragment(
        id: 'frag-${_uuid.v4()}', text: trimmed, createdAt: DateTime.now());
    final list = await load()
      ..insert(0, fragment);
    await _save(list);
    return fragment;
  }

  Future<void> remove(String id) async {
    final list = await load()
      ..removeWhere((f) => f.id == id);
    await _save(list);
  }
}
