import '../models/card_item.dart';
import '../models/guide.dart';

/// 预算纯逻辑：合计、进度、金额文案（可单测）。

/// 所有卡片预计花费合计（没填的按 0，不计入）。
double estimatedCostTotal(List<CardItem> cards) =>
    cards.fold(0.0, (sum, c) => sum + (c.estimatedCost ?? 0));

/// 填了预计花费的站点数。
int costedCardCount(List<CardItem> cards) =>
    cards.where((c) => c.estimatedCost != null).length;

/// 预算使用比例 0..>1；没填总预算或预算<=0 时返回 null。
double? budgetRatio(Guide guide, List<CardItem> cards) {
  final budget = guide.totalBudget;
  if (budget == null || budget <= 0) return null;
  return estimatedCostTotal(cards) / budget;
}

/// 金额文案：整数不带小数，大额带千分位。
String formatMoney(double value) {
  final rounded = value.round();
  final digits = rounded.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return '¥${rounded < 0 ? '-' : ''}$buffer';
}

/// 解析用户输入的金额：空/非法/负数返回 null（视为没填）。
double? parseMoneyInput(String text) {
  final cleaned = text.trim().replaceAll(RegExp(r'[¥￥,，\s元]'), '');
  if (cleaned.isEmpty) return null;
  final value = double.tryParse(cleaned);
  if (value == null || value < 0) return null;
  return value;
}
