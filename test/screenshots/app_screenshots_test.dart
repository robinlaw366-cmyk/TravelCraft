// 截图 harness：用假数据渲染主要界面并导出 PNG，供人工查看 UI 效果。
//
// 运行：flutter test test/screenshots/app_screenshots_test.dart
// 产物：~/workspace/goals/travelcraft/files/*.png（相对项目根目录
//       ../goals/travelcraft/files/）
//
// 说明：
// - 这不是断言型测试，只负责渲染截图；业务代码不为截图做任何改动。
// - 中文字体从系统 Noto Sans CJK 加载（缺失时回退到测试默认字体，
//   中文会变成方框）；MaterialIcons 从 asset bundle 加载。
// - 地图页会尝试真实加载 OSM 瓦片（需要网络），失败时只剩标记与署名。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:adaptive_liquid_glass/adaptive_liquid_glass.dart'
    hide GlassSurface;
import 'package:adaptive_liquid_glass/glass_testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelcraft/models/card_item.dart';
import 'package:travelcraft/models/guide.dart';
import 'package:travelcraft/providers/auth_provider.dart';
import 'package:travelcraft/providers/guide_provider.dart';
import 'package:travelcraft/providers/theme_provider.dart';
import 'package:travelcraft/screens/auth/login_page_v2.dart';
import 'package:travelcraft/screens/main/main_page.dart';
import 'package:travelcraft/screens/map/location_picker_page.dart';
import 'package:travelcraft/screens/profile/help_page.dart';
import 'package:travelcraft/screens/profile/settings_page.dart';
import 'package:travelcraft/screens/guide/guide_detail_page.dart';
import 'package:travelcraft/screens/guide/paste_import_page.dart';
import 'package:travelcraft/screens/profile/memory_page.dart';
import 'package:travelcraft/screens/guide/today_copilot_page.dart';
import 'package:travelcraft/screens/profile/offline_packs_page.dart';
import 'package:travelcraft/services/offline_pack_store.dart';
import 'package:travelcraft/utils/offline_pack.dart';
import 'package:travelcraft/theme/app_themes.dart';
import 'package:travelcraft/services/weather_service.dart';
import 'package:travelcraft/utils/route_optimizer.dart';
import 'package:travelcraft/widgets/guide/route_optimize_dialog.dart';
import 'package:travelcraft/widgets/ui/map_ambience_background.dart';
import 'package:travelcraft/theme/app_tokens.dart';
import 'package:travelcraft/widgets/ui/glass_surface.dart';
import 'package:travelcraft/screens/home/inbox_page.dart';
import 'package:travelcraft/screens/guide/aa_page.dart';
import 'package:travelcraft/services/fragment_store.dart';
import 'package:travelcraft/utils/aa_split.dart';
import 'package:travelcraft/utils/memory_stats.dart';
import 'package:travelcraft/widgets/guide/share_image_card.dart';
import 'package:travelcraft/screens/profile/profile_page_content.dart';
import 'package:travelcraft/screens/home/home_page_content.dart';
import 'package:travelcraft/widgets/common/create_guide_dialog.dart';
import 'package:travelcraft/screens/journal/journal_screens.dart';
import 'package:travelcraft/services/journal_book_store.dart';

const _outDir = String.fromEnvironment('SCREENSHOT_DIR',
    defaultValue: '../goals/travelcraft/files');
const _phoneSize = Size(390, 844);

/// 允许真实网络（OSM 瓦片），绕过 flutter test 的 HttpClient mock。
class _RealHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..connectionTimeout = const Duration(seconds: 10);
  }
}

class _FakeGuideProvider extends GuideProvider {
  _FakeGuideProvider(this._fakeGuides, {this.fakeCards = const []});
  final List<Guide> _fakeGuides;
  final List<CardItem> fakeCards;

  @override
  List<Guide> get guides => _fakeGuides;

  @override
  bool get isLoading => false;

  @override
  String? get errorMessage => null;

  @override
  Guide? get currentGuide => _fakeGuides.isEmpty ? null : _fakeGuides.first;

  @override
  List<CardItem> get currentCards =>
      fakeCards.where((c) => c.guideId == currentGuide?.objectId).toList();

  @override
  Future<void> loadGuides({bool refresh = false}) async {}

  @override
  Future<void> loadGuideDetail(String guideId) async {}

  @override
  Future<List<CardItem>> cardsForFootprint() async => fakeCards;
}

List<CardItem> _fakeCards() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  CardItem card(String name, String time, double lat, double lng, int order,
          {String guideId = 'fake-1', int dayOffset = 0, double? cost}) =>
      CardItem(
        objectId: 'card-$order-$guideId',
        type: CardType.spot,
        locationName: name,
        travelDate: today.add(Duration(days: dayOffset)),
        time: time,
        latitude: lat,
        longitude: lng,
        sortOrder: order,
        guideId: guideId,
        estimatedCost: cost,
      );
  return [
    // fake-1 大理：故意排一个回头路+间隔过短，体检面板有内容可看
    card('大理古城', '09:00', 25.6942, 100.1639, 0, cost: 120),
    card('双廊古镇', '13:00', 25.9126, 100.1908, 1, cost: 260),
    card('崇圣寺三塔', '16:30', 25.7083, 100.1472, 2, cost: 75),
    // 已完成攻略的足迹地点
    card('折多山垭口', '10:00', 30.08, 101.80, 0, guideId: 'fake-4', dayOffset: -18),
    card('新都桥', '16:00', 30.04, 101.49, 1, guideId: 'fake-4', dayOffset: -17),
    card('亚龙湾', '10:00', 18.22, 109.63, 0, guideId: 'fake-5', dayOffset: -38),
  ];
}

List<Guide> _fakeGuides() {
  final now = DateTime.now();
  DateTime day(int offset) =>
      DateTime(now.year, now.month, now.day).add(Duration(days: offset));
  return [
    Guide(
      objectId: 'fake-1',
      title: '大理洱海慢旅行',
      destination: '大理 · 洱海',
      startDate: day(-1),
      endDate: day(3),
      ownerId: 'demo',
      coverPresetId: 'ocean',
      totalBudget: 3000,
    ),
    Guide(
      objectId: 'fake-2',
      title: '京都红叶季五日',
      destination: '京都 · 岚山',
      startDate: day(12),
      endDate: day(16),
      ownerId: 'demo',
      coverPresetId: 'flowers',
    ),
    Guide(
      objectId: 'fake-3',
      title: '成都美食地图',
      destination: '成都 · 宽窄巷子',
      startDate: day(25),
      endDate: day(27),
      ownerId: 'demo',
      coverPresetId: 'city',
    ),
    Guide(
      objectId: 'fake-4',
      title: '川西自驾环线',
      destination: '康定 · 新都桥',
      startDate: day(-20),
      endDate: day(-14),
      ownerId: 'demo',
      coverPresetId: 'mountain',
    ),
    Guide(
      objectId: 'fake-5',
      title: '三亚海岛假期',
      destination: '三亚 · 亚龙湾',
      startDate: day(-40),
      endDate: day(-36),
      ownerId: 'demo',
      coverPresetId: 'sunset',
    ),
  ];
}

/// 假天气：今天起 5 天，含晴/多云/小雨，截图不发真实请求。
WeatherService _fakeWeather() {
  final now = DateTime.now();
  String fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  final days = [for (var i = 0; i < 5; i++) fmt(now.add(Duration(days: i)))];
  const codes = [1, 2, 61, 0, 3];
  const maxs = [26, 25, 22, 27, 24];
  const mins = [14, 15, 16, 13, 15];
  const probs = [10, 30, 80, 0, 20];
  return WeatherService(fetcher: (uri) async {
    // 按请求日期范围切片，模拟真实 API（副驾只查当天就只回一天）
    final start = uri.queryParameters['start_date'] ?? days.first;
    final end = uri.queryParameters['end_date'] ?? days.last;
    final idx = [
      for (var i = 0; i < days.length; i++)
        if (days[i].compareTo(start) >= 0 && days[i].compareTo(end) <= 0) i
    ];
    String listOf(List<Object> values) =>
        '[${idx.map((i) => values[i]).join(',')}]';
    return '{"daily":{'
        '"time":[${idx.map((i) => '"${days[i]}"').join(',')}],'
        '"weather_code":${listOf(codes)},'
        '"temperature_2m_max":${listOf(maxs)},'
        '"temperature_2m_min":${listOf(mins)},'
        '"precipitation_probability_max":${listOf(probs)}'
        '}}';
  });
}

Future<void> _loadFonts() async {
  // MaterialIcons（asset bundle 中随 uses-material-design 提供）
  try {
    final iconData = await rootBundle.load('fonts/MaterialIcons-Regular.otf');
    final loader = FontLoader('MaterialIcons')..addFont(Future.value(iconData));
    await loader.load();
  } catch (_) {
    // 图标字体缺失时图标会显示为方框，不阻断截图。
  }
  // CupertinoIcons（iOS 贴切度再设计后全 app 细线图标走此字体）
  try {
    final iconData = await rootBundle
        .load('packages/cupertino_icons/assets/CupertinoIcons.ttf');
    final loader = FontLoader('packages/cupertino_icons/CupertinoIcons')
      ..addFont(Future.value(iconData));
    await loader.load();
  } catch (_) {
    // 同上，缺失不阻断截图。
  }
  // 中文字体：系统 Noto Sans CJK（Regular + Bold）
  // 优先用提取出的简体中文单字体（TTC 集合注册到 Roboto/Ahem 不生效），
  // 缺失时回退系统 TTC。
  const extracted = [
    '../goals/travelcraft/hidden_files/fonts/NotoSansSC-Regular.otf',
    '../goals/travelcraft/hidden_files/fonts/NotoSansSC-Bold.otf',
  ];
  const systemTtc = [
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
    '/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc',
  ];
  final candidates =
      extracted.every((p) => File(p).existsSync()) ? extracted : systemTtc;
  // 同时注册为 Roboto：部分 TextStyle 没写 fontFamily（如 AppBar 标题、
  // 底部导航 AnimatedDefaultTextStyle），会走平台默认字体 Roboto，
  // 测试环境里不注册就会渲染成方框。
  for (final family in ['NotoSansCJK', 'Roboto', 'Ahem']) {
    final loader = FontLoader(family);
    var added = false;
    for (final path in candidates) {
      final file = File(path);
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
        added = true;
      }
    }
    if (added) await loader.load();
  }
}

ThemeData _screenshotTheme({bool dark = false}) {
  final base = dark ? AppThemes.darkTheme : AppThemes.lightTheme;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'NotoSansCJK'),
    primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'NotoSansCJK'),
    appBarTheme: base.appBarTheme.copyWith(
      titleTextStyle:
          base.appBarTheme.titleTextStyle?.copyWith(fontFamily: 'NotoSansCJK'),
    ),
    // 按钮默认文字样式不走 textTheme.apply，单独补字体避免方框。
    textButtonTheme: TextButtonThemeData(
      style: base.textButtonTheme.style?.copyWith(
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: 'NotoSansCJK', fontWeight: FontWeight.w600),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: base.outlinedButtonTheme.style?.copyWith(
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: 'NotoSansCJK', fontWeight: FontWeight.w600),
        ),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: base.elevatedButtonTheme.style?.copyWith(
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: 'NotoSansCJK', fontWeight: FontWeight.w600),
        ),
      ),
    ),
    dialogTheme: base.dialogTheme.copyWith(
      titleTextStyle:
          base.dialogTheme.titleTextStyle?.copyWith(fontFamily: 'NotoSansCJK'),
      contentTextStyle: base.dialogTheme.contentTextStyle
          ?.copyWith(fontFamily: 'NotoSansCJK'),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: base.filledButtonTheme.style?.copyWith(
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontFamily: 'NotoSansCJK', fontWeight: FontWeight.w600),
        ),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      labelStyle:
          base.chipTheme.labelStyle?.copyWith(fontFamily: 'NotoSansCJK'),
      secondaryLabelStyle: base.chipTheme.secondaryLabelStyle
          ?.copyWith(fontFamily: 'NotoSansCJK'),
    ),
    listTileTheme: base.listTileTheme.copyWith(
      titleTextStyle: base.listTileTheme.titleTextStyle
          ?.copyWith(fontFamily: 'NotoSansCJK'),
      subtitleTextStyle: base.listTileTheme.subtitleTextStyle
          ?.copyWith(fontFamily: 'NotoSansCJK'),
    ),
    snackBarTheme: base.snackBarTheme.copyWith(
      contentTextStyle: base.snackBarTheme.contentTextStyle
          ?.copyWith(fontFamily: 'NotoSansCJK'),
    ),
    bottomNavigationBarTheme: base.bottomNavigationBarTheme.copyWith(
      selectedLabelStyle: base.bottomNavigationBarTheme.selectedLabelStyle
          ?.copyWith(fontFamily: 'NotoSansCJK'),
      unselectedLabelStyle: base.bottomNavigationBarTheme.unselectedLabelStyle
          ?.copyWith(fontFamily: 'NotoSansCJK'),
    ),
  );
}

Widget _wrap(Widget child, {GuideProvider? guideProvider, bool dark = false}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ChangeNotifierProvider(create: (_) => AuthProvider()),
      ChangeNotifierProvider<GuideProvider>(
        create: (_) => guideProvider ?? _FakeGuideProvider(_fakeGuides()),
      ),
    ],
    child: ScreenUtilInit(
      designSize: const Size(375, 812),
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _screenshotTheme(dark: dark),
        builder: (context, child) => LiquidGlassTheme(
          data: const LiquidGlassThemeData(batchImplicitGroups: true),
          child: GlassMaterialBridge(
            child: MapAmbienceBackground(child: child ?? const SizedBox()),
          ),
        ),
        home: child,
      ),
    ),
  );
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String fileName,
) async {
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  // toImage / 文件 IO 必须在真实异步区执行，否则在 fake async 里会挂起。
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory(_outDir);
    await dir.create(recursive: true);
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(byteData!.buffer.asUint8List());
    // ignore: avoid_print
    print('截图已保存: ${file.absolute.path} (${await file.length()} bytes)');
  });
}

Future<GlobalKey> _pumpPage(
  WidgetTester tester,
  Widget page, {
  GuideProvider? guideProvider,
  Duration settle = const Duration(milliseconds: 800),
  bool realHttp = false,
  bool dark = false,
}) async {
  tester.view.physicalSize = _phoneSize * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  Future<void> doPump() async {
    await tester.pumpWidget(
      RepaintBoundary(
          key: key,
          child: _wrap(page, guideProvider: guideProvider, dark: dark)),
    );
    await tester.pump();
    await tester.pump(settle);
    await tester.pump(const Duration(milliseconds: 100));
  }

  if (realHttp) {
    // flutter test 默认 mock HttpClient（返回 400），地图瓦片会被挡；
    // 在真实 HttpOverrides 区里 pump，让 TileLayer 能发真实请求。
    await HttpOverrides.runZoned(doPump,
        createHttpClient: (context) =>
            _RealHttpOverrides().createHttpClient(context));
  } else {
    await doPump();
  }
  return key;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // 截图走 adaptive_liquid_glass 的 iOS 18 shader 路径（shader 在
    // flutter test 不加载，实际为降级模糊；iOS 26 原生效果需真机）。
    GlassTesting.setUp(platform: TargetPlatform.iOS, iosMajorVersion: 18);
    SharedPreferences.setMockInitialValues({});
    HttpOverrides.global = _RealHttpOverrides();
    await _loadFonts();
  });

  testWidgets('01 登录页', (tester) async {
    final key = await _pumpPage(tester, const LoginPageV2());
    await _capture(tester, key, '01-login.png');
  });

  testWidgets('02 首页攻略列表', (tester) async {
    final key = await _pumpPage(tester, const MainPage());
    // IndexedStack 里隐藏的个人页有存量 ListTile 背景警告断言，
    // 不影响截图，吸收掉避免测试误报失败。
    while (tester.takeException() != null) {}
    await _capture(tester, key, '02-home.png');
  });

  testWidgets('03 地图选点页', (tester) async {
    // 整个测试在真实 HttpOverrides 区里跑，瓦片请求才不会被 test mock 挡。
    await HttpOverrides.runZoned(() async {
      final key = await _pumpPage(
        tester,
        const LocationPickerPage(
          // 故宫附近（GCJ-02 存储格式，与历史数据一致）
          initialLatitude: 39.9163,
          initialLongitude: 116.3972,
          initialName: '故宫博物院',
        ),
        settle: const Duration(milliseconds: 500),
        realHttp: true,
      );
      // 给 OSM 瓦片真实网络加载留时间（无网络时跳过，标记与署名仍在）。
      await tester.runAsync(() async {
        try {
          final client = HttpClient();
          final req = await client.getUrl(
              Uri.parse('https://tile.openstreetmap.org/15/26978/12415.png'));
          req.headers.set('User-Agent', 'TravelCraft/1.0 (screenshot test)');
          final resp = await req.close();
          final bytes =
              await resp.fold<int>(0, (sum, chunk) => sum + chunk.length);
          // ignore: avoid_print
          print('OSM 瓦片诊断: HTTP ${resp.statusCode}, $bytes bytes');
          client.close();
        } catch (e) {
          // ignore: avoid_print
          print('OSM 瓦片诊断失败: $e');
        }
        await Future<void>.delayed(const Duration(seconds: 6));
      });
      // 瓦片图片解码是真实异步，多轮 pump 让已下载瓦片上屏。
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(seconds: 1));
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
      }
      await _capture(tester, key, '03-map.png');
    },
        createHttpClient: (context) =>
            _RealHttpOverrides().createHttpClient(context));
  });

  testWidgets('04 设置页', (tester) async {
    final key = await _pumpPage(tester, const SettingsPage());
    await _capture(tester, key, '04-settings.png');
  });

  testWidgets('05 帮助页', (tester) async {
    final key = await _pumpPage(tester, const HelpPage());
    await _capture(tester, key, '05-help.png');
  });

  testWidgets('06 游客首页玻璃底栏', (tester) async {
    final key = await _pumpPage(tester, const MainPage());
    while (tester.takeException() != null) {}
    await _capture(tester, key, '06-guest-home-glass.png');
  });

  testWidgets('07 粘贴导入', (tester) async {
    final key = await _pumpPage(
      tester,
      const PasteImportPage(
        initialText: '大理三日游笔记\n'
            'Day1：洱海生态廊道、喜洲古镇、双廊古镇\n'
            '第二天去大理古城和崇圣寺三塔，晚上逛人民路\n'
            '门票 60元，记得防晒',
      ),
    );
    await _capture(tester, key, '07-paste-import.png');
  });

  testWidgets('08 行程体检', (tester) async {
    final provider = _FakeGuideProvider(_fakeGuides(), fakeCards: _fakeCards());
    final key = await _pumpPage(
      tester,
      GuideDetailPage(guideId: 'fake-1', weatherService: _fakeWeather()),
      guideProvider: provider,
    );
    // 向下滚到体检面板
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -210));
    await tester.pump(const Duration(milliseconds: 400));
    while (tester.takeException() != null) {}
    await _capture(tester, key, '08-trip-health.png');
    // 地图瓦片/动画可能留 pending timer，主动卸载并推进时钟清理。
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
    while (tester.takeException() != null) {}
  });

  testWidgets('09 足迹与三句话', (tester) async {
    final provider = _FakeGuideProvider(_fakeGuides(), fakeCards: _fakeCards());
    final key = await _pumpPage(
      tester,
      const MemoryPage(),
      guideProvider: provider,
    );
    await tester.pump(const Duration(milliseconds: 400));
    while (tester.takeException() != null) {}
    await _capture(tester, key, '09-memory.png');
  });

  testWidgets('10 今日副驾', (tester) async {
    final guides = _fakeGuides();
    final cards = _fakeCards().where((c) => c.guideId == 'fake-1').toList();
    final now = DateTime.now();
    final key = await _pumpPage(
      tester,
      TodayCopilotPage(
        guide: guides.first,
        cards: cards,
        nowOverride: DateTime(now.year, now.month, now.day, 11, 30),
        weatherService: _fakeWeather(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    while (tester.takeException() != null) {}
    await _capture(tester, key, '10-today-copilot.png');
  });

  testWidgets('11 预算进度与体检', (tester) async {
    final provider = _FakeGuideProvider(_fakeGuides(), fakeCards: _fakeCards());
    final key = await _pumpPage(
      tester,
      GuideDetailPage(guideId: 'fake-1', weatherService: _fakeWeather()),
      guideProvider: provider,
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -190));
    await tester.pump(const Duration(milliseconds: 400));
    while (tester.takeException() != null) {}
    await _capture(tester, key, '11-budget-health.png');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
    while (tester.takeException() != null) {}
  });

  testWidgets('12 离线行程包', (tester) async {
    // 先真实存一份离线包，再渲染列表页
    await tester.runAsync(() async {
      final guides = _fakeGuides();
      final cards = _fakeCards().where((c) => c.guideId == 'fake-1').toList();
      await OfflinePackStore().savePack(OfflinePack.build(guides.first, cards));
    });
    final key = await _pumpPage(tester, const OfflinePacksPage());
    await tester.pump(const Duration(milliseconds: 600));
    while (tester.takeException() != null) {}
    await _capture(tester, key, '12-offline-packs.png');
  });

  // ===== 第五轮 A：新主题浅色主要页 + 关键页深色 =====

  testWidgets('13 首页浅色（新主题）', (tester) async {
    final key = await _pumpPage(tester, const MainPage());
    while (tester.takeException() != null) {}
    await _capture(tester, key, '13-home-light.png');
  });

  testWidgets('14 详情浅色（新主题）', (tester) async {
    final provider = _FakeGuideProvider(_fakeGuides(), fakeCards: _fakeCards());
    final key = await _pumpPage(
      tester,
      GuideDetailPage(guideId: 'fake-1', weatherService: _fakeWeather()),
      guideProvider: provider,
    );
    while (tester.takeException() != null) {}
    await _capture(tester, key, '14-detail-light.png');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
    while (tester.takeException() != null) {}
  });

  testWidgets('15 地图浅色（新主题）', (tester) async {
    await HttpOverrides.runZoned(() async {
      final key = await _pumpPage(
        tester,
        const LocationPickerPage(
          initialLatitude: 39.9163,
          initialLongitude: 116.3972,
          initialName: '故宫博物院',
        ),
        settle: const Duration(milliseconds: 500),
        realHttp: true,
      );
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(seconds: 5));
      });
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(seconds: 1));
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
      }
      await _capture(tester, key, '15-map-light.png');
    },
        createHttpClient: (context) =>
            _RealHttpOverrides().createHttpClient(context));
  });

  testWidgets('16 今日副驾浅色（新主题）', (tester) async {
    final guides = _fakeGuides();
    final cards = _fakeCards().where((c) => c.guideId == 'fake-1').toList();
    final now = DateTime.now();
    final key = await _pumpPage(
      tester,
      TodayCopilotPage(
        guide: guides.first,
        cards: cards,
        nowOverride: DateTime(now.year, now.month, now.day, 11, 30),
        weatherService: _fakeWeather(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    while (tester.takeException() != null) {}
    await _capture(tester, key, '16-copilot-light.png');
  });

  testWidgets('17 首页深色', (tester) async {
    final key = await _pumpPage(tester, const MainPage(), dark: true);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '17-home-dark.png');
  });

  testWidgets('18 设置深色', (tester) async {
    final key = await _pumpPage(tester, const SettingsPage(), dark: true);
    await _capture(tester, key, '18-settings-dark.png');
  });

  testWidgets('19 登录浅色（新主题）', (tester) async {
    final key = await _pumpPage(tester, const LoginPageV2());
    await _capture(tester, key, '19-login-light.png');
  });

  testWidgets('20 详情深色', (tester) async {
    final provider = _FakeGuideProvider(_fakeGuides(), fakeCards: _fakeCards());
    final key = await _pumpPage(
      tester,
      GuideDetailPage(guideId: 'fake-1', weatherService: _fakeWeather()),
      guideProvider: provider,
      dark: true,
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -210));
    await tester.pump(const Duration(milliseconds: 400));
    while (tester.takeException() != null) {}
    await _capture(tester, key, '20-detail-dark.png');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
    while (tester.takeException() != null) {}
  });

  // ===== 第五轮 B：地图联动 / 顺序优化 / 天气 =====

  testWidgets('21 地图与列表联动（点标记滚动高亮）', (tester) async {
    final provider = _FakeGuideProvider(_fakeGuides(), fakeCards: _fakeCards());
    final key = await _pumpPage(
      tester,
      GuideDetailPage(guideId: 'fake-1', weatherService: _fakeWeather()),
      guideProvider: provider,
    );
    await tester.pump(const Duration(milliseconds: 400));
    // 点第 2 站标记，列表应滚动到对应卡片并高亮
    final marker = find.bySemanticsLabel(RegExp('第2站'));
    if (marker.evaluate().isNotEmpty) {
      await tester.tap(marker.first);
      // 滚动动画需要多帧推进（单次 pump 大时长不够）
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();
    }
    while (tester.takeException() != null) {}
    // 联动断言：对应卡片已滚动进视口
    final cardRect = tester.getRect(find.text('双廊古镇').first);
    // ignore: avoid_print
    print('21 联动卡片位置: $cardRect');
    expect(cardRect.top, lessThan(844));
    await _capture(tester, key, '21-map-list-linkage.png');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
    while (tester.takeException() != null) {}
  });

  testWidgets('22 顺序优化确认弹窗', (tester) async {
    final cards = _fakeCards().where((c) => c.guideId == 'fake-1').toList();
    final key = await _pumpPage(
      tester,
      Scaffold(
        body: Center(
          child: Builder(
            builder: (context) => FilledButton(
              onPressed: () =>
                  RouteOptimizeDialog.show(context, optimizeGuide(cards)),
              child: const Text('优化顺序'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('优化行程顺序'), findsOneWidget);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '22-route-optimize.png');
  });

  testWidgets('23 天气副驾', (tester) async {
    final guides = _fakeGuides();
    final cards = _fakeCards().where((c) => c.guideId == 'fake-1').toList();
    final now = DateTime.now();
    final key = await _pumpPage(
      tester,
      TodayCopilotPage(
        guide: guides.first,
        cards: cards,
        nowOverride: DateTime(now.year, now.month, now.day, 11, 30),
        weatherService: _fakeWeather(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    while (tester.takeException() != null) {}
    await _capture(tester, key, '23-weather-copilot.png');
  });

  testWidgets('24 碎片收件箱', (tester) async {
    final now = DateTime.now();
    final key = await _pumpPage(
      tester,
      InboxPage(initialFragments: [
        Fragment(id: 'f1', text: '洱海边那家咖啡馆，下午去坐坐', createdAt: now),
        Fragment(id: 'f2', text: '双廊日落观景台', createdAt: now),
        Fragment(id: 'f3', text: '喜洲粑粑老店 人均15元', createdAt: now),
      ]),
    );
    while (tester.takeException() != null) {}
    await _capture(tester, key, '24-inbox.png');
  });

  testWidgets('25 粘贴导入识别时间金额类型', (tester) async {
    final key = await _pumpPage(
      tester,
      const PasteImportPage(
        initialText: '9:30 故宫博物院 门票60元\n'
            '12:30 去吃老字号烤鸭店 人均¥180\n'
            '下午3点半 入住王府井酒店 680元\n'
            '晚上8点 夜游什刹海',
      ),
    );
    while (tester.takeException() != null) {}
    await _capture(tester, key, '25-paste-details.png');
  });

  testWidgets('26 副驾延误顺延预览', (tester) async {
    final guides = _fakeGuides();
    final cards = _fakeCards().where((c) => c.guideId == 'fake-1').toList();
    final now = DateTime.now();
    final key = await _pumpPage(
      tester,
      TodayCopilotPage(
        guide: guides.first,
        cards: cards,
        nowOverride: DateTime(now.year, now.month, now.day, 11, 30),
        weatherService: _fakeWeather(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('延误顺延'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('确认顺延'), findsOneWidget);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '26-copilot-delay.png');
  });

  testWidgets('27 AA 记账分摊', (tester) async {
    final guides = _fakeGuides();
    final key = await _pumpPage(
      tester,
      AaPage(
        guide: guides.first,
        initialMembers: const ['小明', '小红', '阿哲'],
        initialExpenses: [
          AaExpense(
              id: 'e1',
              payer: '小明',
              amount: 360,
              participants: const ['小明', '小红', '阿哲'],
              note: '洱海包车'),
          AaExpense(
              id: 'e2',
              payer: '小红',
              amount: 180,
              participants: const ['小明', '小红'],
              note: '烤鸭晚餐'),
          AaExpense(
              id: 'e3',
              payer: '阿哲',
              amount: 90,
              participants: const ['小明', '小红', '阿哲'],
              note: '门票'),
        ],
      ),
    );
    while (tester.takeException() != null) {}
    await _capture(tester, key, '27-aa-split.png');
  });

  testWidgets('28 足迹城市墙与成就', (tester) async {
    final key = await _pumpPage(
      tester,
      const MemoryPage(),
      guideProvider: _FakeGuideProvider(_fakeGuides(), fakeCards: _fakeCards()),
    );
    await tester.pump(const Duration(milliseconds: 600));
    while (tester.takeException() != null) {}
    await _capture(tester, key, '28-footprint-achievements.png');
  });

  testWidgets('29 手账分享图', (tester) async {
    final guides = _fakeGuides();
    final cards = _fakeCards().where((c) => c.guideId == 'fake-1').toList();
    final key = await _pumpPage(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ShareImageCard(
              guide: guides.first,
              cards: cards,
              nightlyNote: const ['洱海的风很舒服', '喜洲粑粑绝了', '还想再来一次'],
              stats: const FootprintStats(
                  completedGuides: 2,
                  totalGuides: 5,
                  cities: 2,
                  places: 3,
                  travelDays: 12),
            ),
          ),
        ),
      ),
    );
    while (tester.takeException() != null) {}
    await _capture(tester, key, '29-share-image.png');
  });
  // ---- 包内玻璃（30–35）：繁忙彩色底衬托透明感 ----

  testWidgets('30 新材质底栏（繁忙底）', (tester) async {
    final key = await _pumpPage(tester, const _GlassScene30());
    while (tester.takeException() != null) {}
    await _capture(tester, key, '30-liquid-glass-nav.png');
  });

  testWidgets('31 地图繁忙背景玻璃控件', (tester) async {
    final key = await _pumpPage(tester, const _GlassScene31());
    while (tester.takeException() != null) {}
    await _capture(tester, key, '31-liquid-glass-map.png');
  });

  testWidgets('32 玻璃弹窗与对话框', (tester) async {
    final key = await _pumpPage(tester, const _GlassScene32());
    while (tester.takeException() != null) {}
    await _capture(tester, key, '32-liquid-glass-overlays.png');
  });

  testWidgets('33 深色液态玻璃', (tester) async {
    final key = await _pumpPage(tester, const _GlassScene30(), dark: true);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '33-liquid-glass-dark.png');
  });

  testWidgets('34 设置页繁忙背景预览', (tester) async {
    final key = await _pumpPage(tester, const SettingsPage());
    await tester.drag(find.byType(ListView), const Offset(0, -420));
    await tester.pump(const Duration(milliseconds: 600));
    while (tester.takeException() != null) {}
    await _capture(tester, key, '34-liquid-glass-settings.png');
  });

  testWidgets('35 包内三档玻璃对比', (tester) async {
    final key = await _pumpPage(tester, const _GlassScene35());
    while (tester.takeException() != null) {}
    await _capture(tester, key, '35-glass-tiers.png');
  });

  testWidgets('36 个人中心', (tester) async {
    final key = await _pumpPage(
      tester,
      const Scaffold(body: ProfilePageContent()),
      guideProvider: _FakeGuideProvider(_fakeGuides(), fakeCards: _fakeCards()),
    );
    await tester.pump(const Duration(milliseconds: 600));
    while (tester.takeException() != null) {}
    await _capture(tester, key, '36-profile.png');
  });

  // 注：启动页截图曾单独生成（37-splash.png），但 SplashPage 的
  // 跳转/加载动画定时器在 fake async 下无法干净收尾，故不纳入
  // 常驻 harness，避免拖垮整套截图测试。

  testWidgets('38 今日副驾深色', (tester) async {
    final guides = _fakeGuides();
    final cards = _fakeCards().where((c) => c.guideId == 'fake-1').toList();
    final now = DateTime.now();
    final key = await _pumpPage(
      tester,
      TodayCopilotPage(
        guide: guides.first,
        cards: cards,
        nowOverride: DateTime(now.year, now.month, now.day, 11, 30),
        weatherService: _fakeWeather(),
      ),
      dark: true,
    );
    await tester.pump(const Duration(milliseconds: 600));
    while (tester.takeException() != null) {}
    await _capture(tester, key, '38-copilot-dark.png');
  });

  testWidgets('39 个人中心深色', (tester) async {
    final key = await _pumpPage(
      tester,
      const Scaffold(body: ProfilePageContent()),
      guideProvider: _FakeGuideProvider(_fakeGuides(), fakeCards: _fakeCards()),
      dark: true,
    );
    await tester.pump(const Duration(milliseconds: 600));
    while (tester.takeException() != null) {}
    await _capture(tester, key, '39-profile-dark.png');
  });

  // ---- 体验共享原则（规格第八节）核心页 ----
  testWidgets('40 手账本书架与底栏', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final key = await _pumpPage(
      tester,
      const MainPage(),
      guideProvider: _FakeGuideProvider(_fakeGuides(), fakeCards: _fakeCards()),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('手账本'), findsWidgets);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '40-home-onboarding.png');
  });

  testWidgets('41 首页搜索无果空状态', (tester) async {
    SharedPreferences.setMockInitialValues(
        {'onboarding_card_dismissed_v1': true});
    final key = await _pumpPage(
      tester,
      const Scaffold(body: HomePageContent()),
      guideProvider: _FakeGuideProvider(_fakeGuides(), fakeCards: _fakeCards()),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('搜索'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).first, '不存在的地方xyz');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('清除搜索'), findsOneWidget);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '41-home-search-empty.png');
  });

  testWidgets('42 碎片删除撤销条', (tester) async {
    final now = DateTime.now();
    final key = await _pumpPage(
      tester,
      InboxPage(initialFragments: [
        Fragment(id: 'f1', text: '洱海边那家咖啡馆，下午去坐坐', createdAt: now),
        Fragment(id: 'f2', text: '双廊日落观景台', createdAt: now),
      ]),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('删除').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('撤销'), findsOneWidget);
    final undoRect = tester.getRect(find.text('撤销'));
    expect(undoRect.bottom, lessThanOrEqualTo(844));
    while (tester.takeException() != null) {}
    await _capture(tester, key, '42-inbox-undo.png');
  });

  testWidgets('43 粘贴导入分日与汇总', (tester) async {
    final key = await _pumpPage(
      tester,
      const PasteImportPage(
        initialText: '大理之旅\n'
            'Day1：9:30 洱海生态廊道、喜洲古镇\n'
            '第二天：大理古城、崇圣寺三塔 门票75元\n'
            'Day3：双廊古镇',
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.drag(find.byType(ListView), const Offset(0, -520));
    await tester.pump(const Duration(milliseconds: 400));
    while (tester.takeException() != null) {}
    await _capture(tester, key, '43-paste-day-summary.png');
  });

  testWidgets('44 天气失败重试（详情）', (tester) async {
    WeatherService.clearCache();
    final guides = _fakeGuides();
    final key = await _pumpPage(
      tester,
      GuideDetailPage(
        guideId: 'fake-1',
        weatherService: WeatherService(
            fetcher: (_) async =>
                throw Exception('SocketException: Failed host lookup')),
      ),
      guideProvider: _FakeGuideProvider(guides, fakeCards: _fakeCards()),
    );
    await tester.pump(const Duration(milliseconds: 800));
    // 地图瓦片连接 timer（10s）需过期，避免 pending timer 断言。
    await tester.pump(const Duration(seconds: 11));
    expect(find.textContaining('离线'), findsWidgets);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '44-detail-weather-retry.png');
  });

  testWidgets('45 创建攻略机器预填', (tester) async {
    final key = await _pumpPage(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () => CreateGuideDialog.show(context),
              child: const Text('新建攻略'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('新建攻略'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.enterText(find.byType(TextField).first, '大理');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('大理之旅'), findsOneWidget);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '45-create-guide-prefill.png');
  });

  testWidgets('46 手账本书架首屏', (tester) async {
    final books = [
      for (final g in _fakeGuides().take(3))
        JournalBookStore.bookFromGuide(g, g.objectId!),
    ];
    final key = await _pumpPage(tester, BookshelfPage(initialBooks: books));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('手账本'), findsWidgets);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '46-journal-bookshelf.png');
  });

  testWidgets('47 手账自由拼贴编辑', (tester) async {
    final book = JournalBookStore.bookFromGuide(_fakeGuides().first, 'fake-1');
    final key = await _pumpPage(tester, JournalBookPage(book: book));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('编排'));
    await tester.pump(const Duration(milliseconds: 500));
    // B 中简化：未选中只有「+ 加东西」单工具条。
    expect(find.text('加东西'), findsOneWidget);
    expect(find.text('照片'), findsNothing);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '47-journal-editor.png');
    await tester.tap(find.text('加东西'));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('加到这一页'), findsOneWidget);
    expect(find.text('版式 · 点一下就套，可撤销'), findsOneWidget);
    while (tester.takeException() != null) {}
  });

  testWidgets('49 手账素材盘', (tester) async {
    final now = DateTime.now();
    final key = await _pumpPage(
        tester,
        MaterialsPage(initialFragments: [
          Fragment(id: 'f1', text: '喜洲粑粑好吃绝了', createdAt: now),
          Fragment(id: 'f2', text: '在双廊迷路，糗大了', createdAt: now),
          Fragment(id: 'f3', text: '洱海日落，想再去', createdAt: now),
        ]));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('素材盘'), findsWidgets);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '49-journal-materials.png');
  });

  testWidgets('48 手账长拼图分享', (tester) async {
    final book = JournalBookStore.bookFromGuide(_fakeGuides().first, 'fake-1');
    final key = await _pumpPage(tester, LongCollagePage(book: book));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('分享长拼图'), findsWidgets);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '48-journal-long-collage.png');
  });
}

/// 繁忙彩色底：地图色块 + 渐变照片占位 + 路线 + 文字行，
/// 衬托玻璃透明/模糊/饱和度。
class _BusyBackdrop extends StatelessWidget {
  const _BusyBackdrop();
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: t.mapLand)),
        Positioned(
          left: 0,
          top: 0,
          width: 210,
          height: 300,
          child: ColoredBox(color: t.mapWater),
        ),
        Positioned(
          right: 0,
          top: 180,
          width: 190,
          height: 320,
          child: ColoredBox(color: t.mapPark),
        ),
        Positioned(
          left: 24,
          top: 330,
          width: 150,
          height: 150,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [t.accent, t.mapSand],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
          ),
        ),
        Positioned(
          right: 30,
          top: 90,
          child: Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(color: t.mapSand, shape: BoxShape.circle),
          ),
        ),
        Positioned(
          left: 130,
          top: 520,
          width: 200,
          height: 130,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [t.primary, t.mapWater],
              ),
              borderRadius: BorderRadius.circular(24),
            ),
          ),
        ),
        for (var i = 0; i < 6; i++)
          Positioned(
            left: 24,
            top: 120.0 + i * 110,
            child: Text(
              '洱海环线 · 第 ${i + 1} 站 喜洲古镇',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: t.ink.withValues(alpha: 0.75),
              ),
            ),
          ),
      ],
    );
  }
}

class _GlassScene30 extends StatelessWidget {
  const _GlassScene30();
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      body: BackdropGroup(
        child: Stack(
          children: [
            const Positioned.fill(child: _BusyBackdrop()),
            Positioned(
              left: 16,
              right: 16,
              bottom: 28,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  GlassNavBar(
                    currentIndex: 0,
                    onTap: (_) {},
                    tabs: const [
                      GlassNavTab(
                          icon: Icons.map_outlined,
                          activeIcon: Icons.map,
                          label: '首页'),
                      GlassNavTab(
                          icon: Icons.person_outline,
                          activeIcon: Icons.person,
                          label: '我的'),
                    ],
                  ),
                  Positioned(
                    top: -20,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: GlassSurface(
                        borderRadius: BorderRadius.circular(999),
                        padding: const EdgeInsets.all(5),
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            gradient: t.primaryGradient,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.add_rounded,
                              color: Colors.white, size: 32),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassScene31 extends StatelessWidget {
  const _GlassScene31();
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      body: BackdropGroup(
        child: Stack(
          children: [
            const Positioned.fill(child: _BusyBackdrop()),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: GlassSurface(
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(20)),
                child: SafeArea(
                  bottom: false,
                  child: SizedBox(
                    height: 56,
                    child: Row(
                      children: [
                        const SizedBox(width: 12),
                        Icon(Icons.arrow_back_ios_new, color: t.ink, size: 20),
                        const SizedBox(width: 8),
                        Text('选择位置',
                            style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                color: t.ink)),
                        const Spacer(),
                        Text('确定',
                            style: TextStyle(fontSize: 16, color: t.primary)),
                        const SizedBox(width: 16),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              top: 130,
              child: GlassSurface(
                borderRadius: BorderRadius.circular(999),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(
                  height: 52,
                  child: Row(
                    children: [
                      Icon(Icons.search, color: t.inkSecondary),
                      const SizedBox(width: 8),
                      Text('搜索地点（输入后点搜索）', style: TextStyle(color: t.inkHint)),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 16,
              top: 210,
              child: GlassIconButton(
                icon: Icons.my_location_rounded,
                onTap: () {},
              ),
            ),
            Positioned(
              left: 16,
              top: 210,
              child: Row(
                children: [
                  FilterChip(
                    label: const Text('景点'),
                    selected: true,
                    onSelected: (_) {},
                  ),
                  const SizedBox(width: 8),
                  FilterChip(
                    label: const Text('美食'),
                    selected: false,
                    onSelected: (_) {},
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassScene32 extends StatelessWidget {
  const _GlassScene32();
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: _BusyBackdrop()),
          Positioned.fill(
              child: ColoredBox(color: t.scrim.withValues(alpha: 0.35))),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: GlassSurface(
                borderRadius: BorderRadius.circular(28),
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('删除这篇攻略？',
                        style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: t.ink)),
                    const SizedBox(height: 12),
                    Text('删除后无法恢复，行程卡片会一并移除。',
                        style: TextStyle(fontSize: 14, color: t.inkSecondary)),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(onPressed: () {}, child: const Text('取消')),
                        TextButton(
                          onPressed: () {},
                          style: TextButton.styleFrom(foregroundColor: t.error),
                          child: const Text('删除'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: GlassSurface(
              borderRadius: BorderRadius.circular(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4.5,
                    margin: const EdgeInsets.only(top: 10, bottom: 4),
                    decoration: BoxDecoration(
                      color: t.inkHint.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.add_circle_outline_rounded),
                    title: const Text('新建攻略'),
                    subtitle: const Text('手动填写标题、目的地和日期'),
                    onTap: () {},
                  ),
                  ListTile(
                    leading: const Icon(Icons.content_paste_rounded),
                    title: const Text('粘贴导入'),
                    subtitle: const Text('把笔记或聊天记录粘贴进来，自动抽地点'),
                    onTap: () {},
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassScene35 extends StatelessWidget {
  const _GlassScene35();
  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget label(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: t.card.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(text,
                style: TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700, color: t.ink)),
          ),
        );
    Widget bar(GlassMode mode, String text) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: GlassSurface(
            mode: mode,
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 56,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Icon(Icons.map, color: t.primary),
                  Text(text,
                      style:
                          TextStyle(fontWeight: FontWeight.w600, color: t.ink)),
                  Icon(Icons.person_outline, color: t.ink),
                ],
              ),
            ),
          ),
        );
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: _BusyBackdrop()),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label('液态：Glass.regular + auto（iOS 原生/shader）'),
                bar(GlassMode.liquid, '液态玻璃'),
                label('毛玻璃：Glass.frosted + 表面 tint'),
                bar(GlassMode.frosted, '毛玻璃'),
                label('不透明：clear.materialSurface + material'),
                bar(GlassMode.opaque, '不透明'),
                label('圆形玻璃按钮（三档）'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      for (final mode in GlassMode.values) ...[
                        GlassSurface(
                          mode: mode,
                          borderRadius: BorderRadius.circular(999),
                          child: SizedBox(
                            width: 52,
                            height: 52,
                            child:
                                Icon(Icons.my_location_rounded, color: t.ink),
                          ),
                        ),
                        const SizedBox(width: 16),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
