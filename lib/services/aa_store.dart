import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../utils/aa_split.dart';

/// AA 记账本机存储：按攻略存成员与账目（云端/游客都只存本机，
/// 跨设备同步等云端模型定版后再做）。
class AaStore {
  static const _membersKey = 'aa_members_v1';
  static const _expensesKey = 'aa_expenses_v1';

  Future<Map<String, dynamic>> _loadMap(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : {};
    } catch (_) {
      return {};
    }
  }

  Future<void> _saveMap(String key, Map<String, dynamic> map) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(map));
  }

  Future<List<String>> loadMembers(String guideId) async {
    final map = await _loadMap(_membersKey);
    final raw = map[guideId];
    return raw is List ? raw.map((e) => '$e').toList() : [];
  }

  Future<void> saveMembers(String guideId, List<String> members) async {
    final map = await _loadMap(_membersKey);
    map[guideId] = members;
    await _saveMap(_membersKey, map);
  }

  Future<List<AaExpense>> loadExpenses(String guideId) async {
    final map = await _loadMap(_expensesKey);
    final raw = map[guideId];
    if (raw is! List) return [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(AaExpense.fromMap)
        .toList();
  }

  Future<void> _saveExpenses(String guideId, List<AaExpense> expenses) async {
    final map = await _loadMap(_expensesKey);
    map[guideId] = expenses.map((e) => e.toMap()).toList();
    await _saveMap(_expensesKey, map);
  }

  /// 整表替换账目（撤销删除时恢复快照用）。
  Future<void> saveExpenses(String guideId, List<AaExpense> expenses) =>
      _saveExpenses(guideId, expenses);

  Future<void> addExpense(String guideId, AaExpense expense) async {
    final list = await loadExpenses(guideId)
      ..insert(0, expense);
    await _saveExpenses(guideId, list);
  }

  Future<void> removeExpense(String guideId, String expenseId) async {
    final list = await loadExpenses(guideId)
      ..removeWhere((e) => e.id == expenseId);
    await _saveExpenses(guideId, list);
  }
}
