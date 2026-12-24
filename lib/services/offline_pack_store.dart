import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../utils/offline_pack.dart';

/// 离线行程包本机存储（SharedPreferences，Web 兼容）。
/// 只存行程数据，不含地图瓦片（OSM 合规）。
class OfflinePackStore {
  static const _key = 'offline_packs_v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<List<OfflinePack>> loadPacks() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final packs = <OfflinePack>[];
      for (final item in list) {
        try {
          packs.add(OfflinePack.decode(jsonEncode(item)));
        } catch (_) {
          // 单个坏包跳过。
        }
      }
      packs.sort((a, b) => b.exportedAt.compareTo(a.exportedAt));
      return packs;
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveAll(List<OfflinePack> packs) async {
    final prefs = await _prefs;
    await prefs.setString(
      _key,
      jsonEncode(packs.map((p) => p.toJson()).toList()),
    );
  }

  /// 保存/更新一份离线包（同攻略 id 覆盖旧包）。
  Future<void> savePack(OfflinePack pack) async {
    final packs = await loadPacks()
      ..removeWhere((p) => p.guide.objectId == pack.guide.objectId);
    packs.insert(0, pack);
    await _saveAll(packs);
  }

  Future<void> deletePack(String? guideId) async {
    final packs = await loadPacks()
      ..removeWhere((p) => p.guide.objectId == guideId);
    await _saveAll(packs);
  }
}
