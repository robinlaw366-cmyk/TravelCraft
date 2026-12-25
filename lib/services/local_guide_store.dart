import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/card_item.dart';
import '../models/guide.dart';

/// 游客/本地优先数据存储：攻略与卡片以 JSON 存在 SharedPreferences。
///
/// 与云端数据完全隔离（独立 key、本地 id 带 `local-` 前缀）：
/// 登录后切回云端数据，本地数据原样保留在本机，不自动合并、不污染云端。
class LocalGuideStore {
  static const _guidesKey = 'local_guides_v1';
  static const _cardsKey = 'local_cards_v1';
  static const _notesKey = 'nightly_notes_v1';
  static const _checkedKey = 'checked_stops_v1';
  static const _skippedKey = 'skipped_stops_v1';
  static const _syncedKey = 'synced_local_guides_v1';
  static const guestModeKey = 'guest_mode';

  static const _uuid = Uuid();

  static String newLocalId() => 'local-${_uuid.v4()}';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  // ---- 攻略 ----

  Future<List<Guide>> loadGuides() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_guidesKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final guides = list
          .whereType<Map<String, dynamic>>()
          .map(Guide.fromMap)
          .toList()
        ..sort((a, b) =>
            (b.createdAt ?? b.startDate).compareTo(a.createdAt ?? a.startDate));
      return guides;
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveGuides(List<Guide> guides) async {
    final prefs = await _prefs;
    await prefs.setString(
      _guidesKey,
      jsonEncode(guides.map(_guideToStoredMap).toList()),
    );
  }

  Map<String, dynamic> _guideToStoredMap(Guide g) => {
        ...g.toMap(),
        if (g.createdAt != null) 'createdAt': g.createdAt!.toIso8601String(),
        if (g.updatedAt != null) 'updatedAt': g.updatedAt!.toIso8601String(),
      };

  Future<Guide> createGuide(Guide guide) async {
    final now = DateTime.now();
    final created = guide.copyWith(
      objectId: guide.objectId ?? newLocalId(),
      ownerId: guide.ownerId.isEmpty ? 'local-guest' : guide.ownerId,
      createdAt: now,
      updatedAt: now,
    );
    final guides = await loadGuides();
    guides.insert(0, created);
    await _saveGuides(guides);
    return created;
  }

  Future<Guide> updateGuide(Guide guide) async {
    final updated = guide.copyWith(updatedAt: DateTime.now());
    final guides = await loadGuides();
    final index = guides.indexWhere((g) => g.objectId == guide.objectId);
    if (index == -1) {
      guides.insert(0, updated);
    } else {
      guides[index] = updated;
    }
    await _saveGuides(guides);
    return updated;
  }

  Future<void> deleteGuide(String guideId) async {
    final guides = await loadGuides()
      ..removeWhere((g) => g.objectId == guideId);
    await _saveGuides(guides);
    await deleteCardsByGuideId(guideId);
  }

  Future<Guide?> getGuideById(String guideId) async {
    final guides = await loadGuides();
    for (final g in guides) {
      if (g.objectId == guideId) return g;
    }
    return null;
  }

  // ---- 卡片（按 guideId 分组存一个 JSON 对象） ----

  Future<Map<String, List<CardItem>>> _loadAllCards() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_cardsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (guideId, value) => MapEntry(
          guideId,
          (value as List<dynamic>)
              .whereType<Map<String, dynamic>>()
              .map(CardItem.fromMap)
              .toList(),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveAllCards(Map<String, List<CardItem>> all) async {
    final prefs = await _prefs;
    await prefs.setString(
      _cardsKey,
      jsonEncode(
        all.map((k, v) => MapEntry(k, v.map((c) => c.toMap()).toList())),
      ),
    );
  }

  Future<List<CardItem>> loadCards(String guideId) async {
    final all = await _loadAllCards();
    final cards = all[guideId] ?? [];
    cards.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    return cards;
  }

  /// 全部本地卡片（足迹统计用）。
  Future<List<CardItem>> loadEveryCard() async {
    final all = await _loadAllCards();
    return all.values.expand((cards) => cards).toList();
  }

  Future<CardItem> createCard(CardItem card) async {
    final created = card.copyWith(objectId: card.objectId ?? newLocalId());
    final all = await _loadAllCards();
    all.putIfAbsent(created.guideId, () => []).add(created);
    await _saveAllCards(all);
    return created;
  }

  Future<List<CardItem>> createCards(List<CardItem> cards) async {
    final all = await _loadAllCards();
    final created = <CardItem>[];
    for (final card in cards) {
      final c = card.copyWith(objectId: card.objectId ?? newLocalId());
      all.putIfAbsent(c.guideId, () => []).add(c);
      created.add(c);
    }
    await _saveAllCards(all);
    return created;
  }

  Future<CardItem> updateCard(CardItem card) async {
    final all = await _loadAllCards();
    final list = all[card.guideId] ?? [];
    final index = list.indexWhere((c) => c.objectId == card.objectId);
    if (index == -1) {
      list.add(card);
    } else {
      list[index] = card;
    }
    all[card.guideId] = list;
    await _saveAllCards(all);
    return card;
  }

  Future<void> updateCards(List<CardItem> cards) async {
    for (final card in cards) {
      await updateCard(card);
    }
  }

  Future<void> deleteCard(String guideId, String cardId) async {
    final all = await _loadAllCards();
    all[guideId]?.removeWhere((c) => c.objectId == cardId);
    await _saveAllCards(all);
  }

  Future<void> deleteCardsByGuideId(String guideId) async {
    final all = await _loadAllCards()
      ..remove(guideId);
    await _saveAllCards(all);
  }

  // ---- 每晚三句话（按攻略存本地，云端/游客都只存本机） ----

  Future<Map<String, List<String>>> _loadNotes() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_notesKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (k, v) => MapEntry(
          k,
          (v as List<dynamic>).map((e) => e.toString()).toList(),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  /// 返回恰好 3 句（不足补空串）。
  Future<List<String>> loadNightlyNote(String guideId) async {
    final notes = await _loadNotes();
    final list = notes[guideId] ?? const <String>[];
    return List.generate(3, (i) => i < list.length ? list[i] : '');
  }

  Future<void> saveNightlyNote(String guideId, List<String> lines) async {
    final notes = await _loadNotes();
    notes[guideId] = List.generate(
      3,
      (i) => i < lines.length ? lines[i].trim() : '',
    );
    final prefs = await _prefs;
    await prefs.setString(_notesKey, jsonEncode(notes));
  }

  // ---- 今日副驾打勾状态（按攻略存本机，云端/游客都只存本机） ----

  Future<Map<String, List<String>>> _loadChecked() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_checkedKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (k, v) => MapEntry(k, (v as List<dynamic>).map((e) => '$e').toList()),
      );
    } catch (_) {
      return {};
    }
  }

  Future<Set<String>> loadCheckedStops(String guideId) async {
    final all = await _loadChecked();
    return (all[guideId] ?? const <String>[]).toSet();
  }

  Future<void> saveCheckedStops(String guideId, Set<String> cardIds) async {
    final all = await _loadChecked();
    all[guideId] = cardIds.toList();
    final prefs = await _prefs;
    await prefs.setString(_checkedKey, jsonEncode(all));
  }

  // ---- 今日副驾跳过标记（不删数据，可恢复） ----

  Future<Set<String>> loadSkippedStops(String guideId) async {
    final prefs = await _prefs;
    final raw = prefs.getString(_skippedKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = decoded[guideId];
      return list is List ? list.map((e) => '$e').toSet() : {};
    } catch (_) {
      return {};
    }
  }

  Future<void> saveSkippedStops(String guideId, Set<String> cardIds) async {
    final prefs = await _prefs;
    Map<String, dynamic> all = {};
    final raw = prefs.getString(_skippedKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        all = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {}
    }
    all[guideId] = cardIds.toList();
    await prefs.setString(_skippedKey, jsonEncode(all));
  }

  /// 已写过三句话的攻略数（成就用）。
  Future<int> countNightlyNotesWritten() async {
    final notes = await _loadNotes();
    return notes.values
        .where((lines) => lines.any((l) => l.trim().isNotEmpty))
        .length;
  }

  // ---- 游客攻略上云合并标记 ----

  /// 已成功同步到云端的本地攻略 id 集合（避免重复上传）。
  Future<Set<String>> loadSyncedLocalGuideIds() async {
    final prefs = await _prefs;
    return (prefs.getStringList(_syncedKey) ?? const <String>[]).toSet();
  }

  Future<void> markLocalGuideSynced(String localGuideId) async {
    final synced = await loadSyncedLocalGuideIds()
      ..add(localGuideId);
    final prefs = await _prefs;
    await prefs.setStringList(_syncedKey, synced.toList());
  }

  /// 还没同步到云端的本地攻略（登录后提示合并用）。
  Future<List<Guide>> loadUnsyncedLocalGuides() async {
    final synced = await loadSyncedLocalGuideIds();
    final guides = await loadGuides();
    return guides
        .where((g) => g.objectId != null && !synced.contains(g.objectId))
        .toList();
  }
}
