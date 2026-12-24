import '../models/card_item.dart';

/// 卡片顺序与地图联动的纯逻辑（无 Flutter 依赖，可单测）。
///
/// 全 app 统一的展示顺序口径：先按行程日期，再按用户排的
/// [CardItem.sortOrder]，同 sortOrder 时按时间，最后按名称兜底
/// 保证排序稳定。详情页、时间线、体检、副驾、地图路线都应走这里，
/// 否则「一键优化顺序」改了 sortOrder 页面却不跟着变。

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

int compareCardsForDisplay(CardItem a, CardItem b) {
  final byDay = dayOf(a.travelDate).compareTo(dayOf(b.travelDate));
  if (byDay != 0) return byDay;
  final byOrder = a.sortOrder.compareTo(b.sortOrder);
  if (byOrder != 0) return byOrder;
  final byTime = (a.time ?? '').compareTo(b.time ?? '');
  if (byTime != 0) return byTime;
  return a.locationName.compareTo(b.locationName);
}

/// 返回按展示顺序排好的副本，不改原列表。
List<CardItem> sortedForDisplay(List<CardItem> cards) =>
    List<CardItem>.from(cards)..sort(compareCardsForDisplay);

/// 两张卡片是否为同一张。objectId 都非空时以它为准；
/// 任一为空时不能只看 objectId（两张未保存卡片会误判为同一张），
/// 退回对象同一性。
bool isSameCard(CardItem? a, CardItem? b) {
  if (a == null || b == null) return false;
  if (identical(a, b)) return true;
  final idA = a.objectId;
  final idB = b.objectId;
  if (idA == null || idB == null) return false;
  return idA == idB;
}

/// 地图上能打标记的卡片（有坐标），保持展示顺序。
/// 路线虚线与标记序号都以这个序列为准。
List<CardItem> locatedInDisplayOrder(List<CardItem> cards) =>
    sortedForDisplay(cards).where((c) => c.hasLocation).toList();

/// 卡片在地图标记序列中的序号（从 1 起）；无坐标或不在列表中返回 null。
int? markerSequenceOf(List<CardItem> cards, CardItem card) {
  if (!card.hasLocation) return null;
  final located = locatedInDisplayOrder(cards);
  for (var i = 0; i < located.length; i++) {
    if (isSameCard(located[i], card)) return i + 1;
  }
  return null;
}

/// 点标记后列表应滚动到的卡片在展示序列中的下标；找不到返回 null。
int? displayIndexOfCard(List<CardItem> cards, CardItem card) {
  final sorted = sortedForDisplay(cards);
  for (var i = 0; i < sorted.length; i++) {
    if (isSameCard(sorted[i], card)) return i;
  }
  return null;
}
