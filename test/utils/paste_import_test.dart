import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/utils/paste_import.dart';

void main() {
  group('extractPlaceCandidates', () {
    test('顿号与换行分隔、Day 前缀', () {
      final result = extractPlaceCandidates(
        'Day1：洱海生态廊道、喜洲古镇、双廊古镇\n'
        '第二天：大理古城，崇圣寺三塔',
      );
      expect(result, ['洱海生态廊道', '喜洲古镇', '双廊古镇', '大理古城', '崇圣寺三塔']);
    });

    test('序号、时间、emoji 前缀被剥离', () {
      final result = extractPlaceCandidates(
        '1. 故宫博物院\n09:30 天安门广场\n📍 景山公园',
      );
      expect(result, ['故宫博物院', '天安门广场', '景山公园']);
    });

    test('过滤纯数字、价格、日期与无意义词', () {
      final result = extractPlaceCandidates(
        '推荐\n门票 60元\n2026年5月1日\n12345\n颐和园\n必去',
      );
      expect(result, ['颐和园']);
    });

    test('去重保序', () {
      final result = extractPlaceCandidates('西湖、灵隐寺、西湖、雷峰塔、灵隐寺');
      expect(result, ['西湖', '灵隐寺', '雷峰塔']);
    });

    test('冒号说明取地点名，动词前缀剥离', () {
      final result = extractPlaceCandidates('宽窄巷子：吃小吃的地方\n去锦里古街');
      expect(result, contains('宽窄巷子'));
      expect(result, contains('锦里古街'));
    });

    test('空文本返回空', () {
      expect(extractPlaceCandidates(''), isEmpty);
      expect(extractPlaceCandidates('   \n  '), isEmpty);
    });

    test('箭头分隔的路线', () {
      final result = extractPlaceCandidates('成都东站→春熙路→太古里→九眼桥');
      expect(result, ['成都东站', '春熙路', '太古里', '九眼桥']);
    });
  });
}
