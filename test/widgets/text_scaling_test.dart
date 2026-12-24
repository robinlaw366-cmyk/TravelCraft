import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/models/guide.dart';
import 'package:travelcraft/providers/guide_provider.dart';
import 'package:travelcraft/screens/guide/guide_detail_page.dart';
import 'package:travelcraft/screens/guide/today_copilot_page.dart';
import 'package:travelcraft/services/weather_service.dart';
import 'package:travelcraft/theme/app_themes.dart';
import 'package:travelcraft/utils/route_optimizer.dart';
import 'package:travelcraft/widgets/guide/route_optimize_dialog.dart';
import 'package:travelcraft/widgets/ui/map_ambience_background.dart';

/// 无障碍自检：系统字体放大 2 倍时关键页面不溢出（RenderFlex overflow
/// 会以 exception 形式被 takeException 捕获）。
class _FakeGuideProvider extends GuideProvider {
  _FakeGuideProvider(this._guide, this._cards);
  final Guide _guide;
  final List<CardItem> _cards;

  @override
  bool get isLoading => false;
  @override
  String? get errorMessage => null;
  @override
  Guide? get currentGuide => _guide;
  @override
  List<CardItem> get currentCards => _cards;
  @override
  Future<void> loadGuideDetail(String guideId) async {}
}

void main() {
  final today = DateTime.now();
  final day = DateTime(today.year, today.month, today.day);
  final guide = Guide(
    objectId: 'g1',
    title: '大理洱海慢旅行攻略标题比较长的情况',
    destination: '大理 · 洱海',
    startDate: day,
    endDate: day.add(const Duration(days: 2)),
    ownerId: 'demo',
    totalBudget: 3000,
  );
  CardItem card(String name, int order, double lat, double lng,
          {String? time}) =>
      CardItem(
        objectId: 'c$order',
        type: CardType.spot,
        locationName: name,
        travelDate: day,
        time: time,
        latitude: lat,
        longitude: lng,
        sortOrder: order,
        guideId: 'g1',
        estimatedCost: 120,
      );
  final cards = [
    card('大理古城人民路', 0, 25.6942, 100.1639, time: '09:00'),
    card('双廊古镇玉几岛', 1, 25.9126, 100.1908, time: '13:00'),
    card('崇圣寺三塔文化旅游区', 2, 25.7083, 100.1472, time: '16:30'),
  ];
  final fakeWeather = WeatherService(
    fetcher: (uri) async => '''
{"daily":{"time":["${day.toIso8601String().substring(0, 10)}"],
"weather_code":[61],"temperature_2m_max":[22],"temperature_2m_min":[15],
"precipitation_probability_max":[80]}}''',
  );

  Widget wrap(Widget child) {
    return ChangeNotifierProvider<GuideProvider>(
      create: (_) => _FakeGuideProvider(guide, cards),
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (context, _) => MaterialApp(
          theme: AppThemes.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: MapAmbienceBackground(child: child ?? const SizedBox()),
          ),
          home: child,
        ),
      ),
    );
  }

  Future<void> pumpAt2x(WidgetTester tester, Widget page) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(page));
    await tester.pump(const Duration(milliseconds: 600));
  }

  testWidgets('详情页 2 倍字体不溢出', (tester) async {
    await pumpAt2x(
      tester,
      GuideDetailPage(guideId: 'g1', weatherService: fakeWeather),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
  });

  testWidgets('今日副驾 2 倍字体不溢出', (tester) async {
    await pumpAt2x(
      tester,
      TodayCopilotPage(
        guide: guide,
        cards: cards,
        nowOverride: day.add(const Duration(hours: 11)),
        weatherService: fakeWeather,
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('优化确认弹窗 2 倍字体不溢出', (tester) async {
    await pumpAt2x(
      tester,
      Scaffold(body: RouteOptimizeDialog(result: optimizeGuide(cards))),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('应用新顺序'), findsOneWidget);
  });
}
