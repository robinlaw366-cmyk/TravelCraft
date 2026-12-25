import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/utils/experience_rules.dart';
import 'package:travelcraft/utils/paste_import.dart';

CardItem _card(String name, DateTime date,
        {String? time, CardType type = CardType.spot}) =>
    CardItem(
      type: type,
      locationName: name,
      travelDate: date,
      time: time,
      sortOrder: 0,
      guideId: 'g1',
    );

void main() {
  group('攻略名生成（目的地预填）', () {
    test('大理 → 大理之旅', () {
      expect(guideTitleFromDestination('大理'), '大理之旅');
    });
    test('带子区域取首段', () {
      expect(guideTitleFromDestination('大理 · 洱海'), '大理之旅');
      expect(guideTitleFromDestination('日本·东京'), '日本之旅');
    });
    test('已有后缀不重复加', () {
      expect(guideTitleFromDestination('大理之旅'), '大理之旅');
      expect(guideTitleFromDestination('京都红叶游'), '京都红叶游');
    });
    test('空目的地不预填', () {
      expect(guideTitleFromDestination(''), isNull);
      expect(guideTitleFromDestination('  '), isNull);
    });
  });

  group('开始日平移保持天数', () {
    test('3 天行程改开始日，结束日等量平移', () {
      final shifted = shiftDateRangeKeepingDays(
        DateTime(2026, 1, 10),
        DateTime(2026, 1, 12),
        DateTime(2026, 2, 1),
      );
      expect(shifted.start, DateTime(2026, 2, 1));
      expect(shifted.end, DateTime(2026, 2, 3));
    });
    test('非法范围结束=新开始', () {
      final shifted = shiftDateRangeKeepingDays(
        DateTime(2026, 1, 12),
        DateTime(2026, 1, 10),
        DateTime(2026, 2, 1),
      );
      expect(shifted.end, DateTime(2026, 2, 1));
    });
  });

  group('站点日期/时间预填', () {
    final start = DateTime(2026, 3, 1);
    final end = DateTime(2026, 3, 3);
    test('选最空一天，并列取最早', () {
      expect(emptiestDay(start, end, []), start);
      expect(
        emptiestDay(start, end, [_card('a', start), _card('b', start)]),
        DateTime(2026, 3, 2),
      );
      expect(
        emptiestDay(start, end, [
          _card('a', start),
          _card('b', DateTime(2026, 3, 2)),
          _card('c', DateTime(2026, 3, 2)),
        ]),
        DateTime(2026, 3, 3),
      );
    });
    test('无站点按类型默认时间', () {
      expect(suggestedTimeForDay([], CardType.spot), '09:00');
      expect(suggestedTimeForDay([], CardType.food), '12:00');
      expect(suggestedTimeForDay([], CardType.hotel), '20:00');
    });
    test('接最后一站顺排（停留+路程）', () {
      // 景点 09:00 + 停留 120 + 路程 30 = 11:30
      expect(
        suggestedTimeForDay([_card('a', start, time: '09:00')], CardType.food),
        '11:30',
      );
    });
    test('住宿不早于 18:00，封顶 22:30', () {
      expect(
        suggestedTimeForDay([_card('a', start, time: '09:00')], CardType.hotel),
        '18:00',
      );
      expect(
        suggestedTimeForDay([_card('a', start, time: '21:00')], CardType.spot),
        '22:30',
      );
    });
    test('名称推断类型', () {
      expect(inferPlaceType('洱海边民宿'), CardType.hotel);
      expect(inferPlaceType('喜洲粑粑餐厅'), CardType.food);
      expect(inferPlaceType('崇圣寺三塔'), CardType.spot);
    });
  });

  group('碎片多行拆条', () {
    test('多行拆多条，剥序号去空行保序去重', () {
      expect(
        splitFragmentLines('1. 洱海生态廊道\n- 喜洲古镇\n\n洱海生态廊道\n双廊'),
        ['洱海生态廊道', '喜洲古镇', '双廊'],
      );
    });
    test('单行一条，空文本为空', () {
      expect(splitFragmentLines('大理古城'), ['大理古城']);
      expect(splitFragmentLines('  \n '), isEmpty);
    });
  });

  group('空状态分原因', () {
    test('无攻略→无数据，有搜索→搜索无果，否则筛选无果', () {
      expect(
          homeEmptyReason(totalGuides: 0, searchQuery: ''), EmptyReason.noData);
      expect(homeEmptyReason(totalGuides: 3, searchQuery: '大理'),
          EmptyReason.searchNoResult);
      expect(homeEmptyReason(totalGuides: 3, searchQuery: ' '),
          EmptyReason.filterNoResult);
    });
  });

  group('位置权限决策', () {
    test('未说明先说明，已说明才请求', () {
      expect(
        locationNextAction(
            purposeExplained: false,
            serviceEnabled: true,
            permission: 'denied'),
        LocationNextAction.explainPurpose,
      );
      expect(
        locationNextAction(
            purposeExplained: true, serviceEnabled: true, permission: 'denied'),
        LocationNextAction.requestPermission,
      );
    });
    test('服务关闭去设置，永久拒绝给替代，已授权直接定位', () {
      expect(
        locationNextAction(
            purposeExplained: true,
            serviceEnabled: false,
            permission: 'whileInUse'),
        LocationNextAction.openLocationSettings,
      );
      expect(
        locationNextAction(
            purposeExplained: true,
            serviceEnabled: true,
            permission: 'deniedForever'),
        LocationNextAction.deniedFallback,
      );
      expect(
        locationNextAction(
            purposeExplained: true,
            serviceEnabled: true,
            permission: 'whileInUse'),
        LocationNextAction.locate,
      );
    });
  });

  group('粘贴分日落位', () {
    test('DayX/第X天标记识别（阿拉伯+中文数字）', () {
      expect(parseDayMarker('Day1：洱海'), 0);
      expect(parseDayMarker('day 3 去双廊'), 2);
      expect(parseDayMarker('第二天去大理古城'), 1);
      expect(parseDayMarker('第十一天返程'), 10);
      expect(parseDayMarker('洱海生态廊道'), isNull);
      expect(parseDayMarker('玩一天就够'), isNull);
    });
    test('抽取带分日偏移，后续行继承直到新标记', () {
      final places = extractPlaceDetails(
        'Day1：洱海生态廊道、喜洲古镇\n双廊古镇\n第二天：大理古城、崇圣寺三塔',
      );
      final byName = {for (final p in places) p.name: p.dayOffset};
      expect(byName['洱海生态廊道'], 0);
      expect(byName['喜洲古镇'], 0);
      expect(byName['双廊古镇'], 0);
      expect(byName['大理古城'], 1);
      expect(byName['崇圣寺三塔'], 1);
    });
    test('落位相对首日钳制到攻略范围', () {
      final start = DateTime(2026, 4, 1);
      final end = DateTime(2026, 4, 3);
      expect(importDateForOffset(start, end, 1), DateTime(2026, 4, 2));
      expect(importDateForOffset(start, end, 9), end);
      expect(importDateForOffset(start, end, null), start);
    });
    test('标题/目的地/天数预填推断', () {
      final meta = inferPasteMeta('大理之旅\nDay1：洱海\nDay3：双廊');
      expect(meta.title, '大理之旅');
      expect(meta.destination, '大理');
      expect(meta.days, 3);
      final explicit = inferPasteMeta('目的地：京都\n清水寺、伏见稻荷');
      expect(explicit.destination, '京都');
      expect(explicit.days, isNull);
      final none = inferPasteMeta('洱海生态廊道、喜洲古镇');
      expect(none.title, isNull);
      expect(none.destination, isNull);
    });
  });
}
