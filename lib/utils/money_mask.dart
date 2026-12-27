import '../models/journal_book.dart';

/// 脱敏统一口径（双端一致）：阿拉伯与中文数字金额都藏。
///
/// 命中：¥380 / 380元 / 380块 / 三百元 / 五十块 / 一千二 / 两千五 /
/// 人均… / 总共花… / 花了…。宁可多藏不可漏藏，但「三百人」
/// 「一百个台阶」这类计数不藏（量词负向前瞻）。
final RegExp _moneyPattern = RegExp(
  r'[¥￥]\s*[\d零一二三四五六七八九十百千万两]'
  r'|\d+(?:\.\d+)?\s*(?:元|块钱|块)'
  r'|[零一二三四五六七八九十百千万两]+\s*(?:元|块钱|块|钱)'
  r'|[一二三四五六七八九两][千][一二三四五六七八九百十]*(?![个名位天米步岁次人])'
  r'|[一二三四五六七八九两]百[一二三四五六七八九十]?(?![个名位天米步岁次人])'
  r'|人均|总共花|一共花|花了|合计|总价',
);

/// 注脚/tag 里写了钱数，分享脱敏时整件藏起。
bool hasMoneyContent(String content) => _moneyPattern.hasMatch(content);

/// 一页里脱敏会藏掉的件数：票根整件 + 带金额的任意元素。
int desensitizedHiddenCount(JournalPage page) => page.elements
    .where(
        (e) => e.type == CanvasElementType.ticket || hasMoneyContent(e.content))
    .length;

/// 脱敏时目录/分享文案里可见的 tag：带金额的 tag 同样不出现，
/// 否则画布藏了、目录照样漏。
List<String> visibleTags(JournalPage page, {required bool desensitized}) =>
    desensitized
        ? page.tags.where((t) => !hasMoneyContent(t)).toList()
        : page.tags;
