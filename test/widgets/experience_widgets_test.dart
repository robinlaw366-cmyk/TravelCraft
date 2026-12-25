import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/models/guide.dart';
import 'package:travelcraft/providers/auth_provider.dart';
import 'package:travelcraft/providers/guide_provider.dart';
import 'package:travelcraft/screens/home/home_page_content.dart';
import 'package:travelcraft/services/weather_service.dart';
import 'package:travelcraft/theme/app_themes.dart';
import 'package:travelcraft/widgets/common/create_guide_dialog.dart';
import 'package:travelcraft/widgets/common/undo_snack_bar.dart';
import 'package:travelcraft/widgets/guide/weather_strip.dart';

class _FakeGuideProvider extends GuideProvider {
  _FakeGuideProvider(this._guides);
  final List<Guide> _guides;
  @override
  List<Guide> get guides => _guides;
  @override
  bool get isLoading => false;
  @override
  String? get errorMessage => null;
  @override
  Future<void> loadGuides({bool refresh = false}) async {}
}

Widget _wrap(Widget child, {List<Guide> guides = const []}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthProvider()),
      ChangeNotifierProvider<GuideProvider>(
          create: (_) => _FakeGuideProvider(guides)),
    ],
    child: ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (context, _) => MaterialApp(
        theme: AppThemes.lightTheme,
        home: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    final view = TestWidgetsFlutterBinding.instance.platformDispatcher.views.first;
    view.physicalSize = const Size(390, 844) * 2;
    view.devicePixelRatio = 2;
  });

  testWidgets('三步引导卡显示且关闭后持久化不再打扰', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(_wrap(const HomePageContent()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('三步开始'), findsOneWidget);
    expect(find.text('记碎片'), findsOneWidget);
    expect(find.text('看体检'), findsOneWidget);
    expect(find.text('开副驾'), findsOneWidget);

    await tester.tap(find.byTooltip('关闭引导'));
    await tester.pump();
    expect(find.text('三步开始'), findsNothing);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('onboarding_card_dismissed_v1'), isTrue);

    // 重新进入（新实例）不再显示。
    await tester.pumpWidget(_wrap(const HomePageContent()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('三步开始'), findsNothing);
  });

  testWidgets('首页空状态分原因：无数据给新建/示例/粘贴下一步', (tester) async {
    SharedPreferences.setMockInitialValues(
        {'onboarding_card_dismissed_v1': true});
    await tester.pumpWidget(_wrap(const HomePageContent()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('还没有攻略'), findsOneWidget);
    expect(find.text('创建攻略'), findsOneWidget);
    expect(find.text('粘贴笔记导入'), findsOneWidget);
  });

  testWidgets('撤销条 5 秒窗口内可撤销', (tester) async {
    var undone = false;
    await tester.pumpWidget(_wrap(Builder(
      builder: (context) => TextButton(
        onPressed: () => showUndoSnackBar(
          context,
          message: '已删除这条碎片',
          onUndo: () => undone = true,
        ),
        child: const Text('删除'),
      ),
    )));
    await tester.tap(find.text('删除'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('已删除这条碎片'), findsOneWidget);
    final rect = tester.getRect(find.text('撤销'));
    // 撤销条必须在屏幕内（底栏上方），不能被 margin 推出画面。
    expect(rect.bottom, lessThanOrEqualTo(844));
    expect(rect.top, greaterThan(0));
    await tester.tap(find.text('撤销'));
    await tester.pump();
    expect(undone, isTrue);
  });

  testWidgets('天气失败区分离线并给重试，点重试恢复', (tester) async {
    WeatherService.clearCache();
    var calls = 0;
    final service = WeatherService(fetcher: (uri) async {
      calls++;
      if (calls == 1) {
        throw Exception('SocketException: Failed host lookup');
      }
      final start = uri.queryParameters['start_date'];
      return '{"daily":{"time":["$start"],"weather_code":[0],'
          '"temperature_2m_max":[20.0],"temperature_2m_min":[10.0],'
          '"precipitation_probability_max":[0]}}';
    });
    final today = DateTime.now();
    final card = CardItem(
      type: CardType.spot,
      locationName: '大理古城',
      travelDate: today,
      sortOrder: 0,
      guideId: 'g1',
      latitude: 25.6,
      longitude: 100.2,
    );
    await tester.pumpWidget(_wrap(WeatherStrip(
      cards: [card],
      startDate: today,
      endDate: today,
      service: service,
    )));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('离线'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);

    await tester.tap(find.text('重试'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('目的地天气'), findsOneWidget);
    expect(find.text('晴'), findsOneWidget);
  });

  testWidgets('天气无坐标说明原因不给重试', (tester) async {
    final today = DateTime.now();
    final card = CardItem(
      type: CardType.spot,
      locationName: '无坐标站点',
      travelDate: today,
      sortOrder: 0,
      guideId: 'g1',
    );
    await tester.pumpWidget(_wrap(WeatherStrip(
      cards: [card],
      startDate: today,
      endDate: today,
    )));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('还没有坐标'), findsOneWidget);
    expect(find.text('重试'), findsNothing);
  });

  testWidgets('创建攻略：目的地自动生成标题，手改后不覆盖', (tester) async {
    await tester.pumpWidget(_wrap(const CreateGuideDialog()));
    await tester.pump();
    final fields = find.byType(TextField);
    // 顺序：目的地、标题、预算
    await tester.enterText(fields.at(0), '大理');
    await tester.pump();
    expect(find.text('大理之旅'), findsOneWidget);
    // 手改标题后再改目的地，标题保持手改值。
    await tester.enterText(fields.at(1), '洱海慢行');
    await tester.enterText(fields.at(0), '丽江');
    await tester.pump();
    expect(find.text('洱海慢行'), findsOneWidget);
    expect(find.text('丽江之旅'), findsNothing);
  });
}
