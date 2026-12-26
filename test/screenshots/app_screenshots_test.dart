// 截图 harness：假数据渲染手账核心界面并导出 PNG，供人工查看。
// 运行：flutter test test/screenshots/app_screenshots_test.dart
// 产物：../goals/travelcraft/files/（SCREENSHOT_DIR 可覆盖）。
// 旧版工具已删除，这里只截手账本/素材/我的核心屏。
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
import 'package:travelcraft/models/journal_book.dart';
import 'package:travelcraft/providers/theme_provider.dart';
import 'package:travelcraft/screens/journal/journal_screens.dart';
import 'package:travelcraft/screens/main/main_page.dart';
import 'package:travelcraft/screens/profile/profile_page_content.dart';
import 'package:travelcraft/services/fragment_store.dart';
import 'package:travelcraft/services/journal_book_store.dart';
import 'package:travelcraft/theme/app_themes.dart';
import 'package:travelcraft/widgets/ui/map_ambience_background.dart';

const _outDir = String.fromEnvironment('SCREENSHOT_DIR',
    defaultValue: '../goals/travelcraft/files');
const _phoneSize = Size(390, 844);

List<JournalBook> _fakeBooks() {
  Map<String, dynamic> g(String id, String title, String dest, int days) => {
        'objectId': id,
        'title': title,
        'destination': dest,
        'startDate':
            DateTime.now().subtract(Duration(days: days)).toIso8601String(),
        'endDate':
            DateTime.now().subtract(Duration(days: days - 2)).toIso8601String(),
      };
  return [
    JournalBookStore.bookFromGuideMap(g('fake-1', '大理三日', '大理', 3), 'fake-1'),
    JournalBookStore.bookFromGuideMap(g('fake-2', '成都吃喝', '成都', 20), 'fake-2'),
    JournalBookStore.bookFromGuideMap(g('fake-3', '青岛看海', '青岛', 40), 'fake-3'),
  ];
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

Widget _wrap(Widget child, {bool dark = false}) {
  return ChangeNotifierProvider(
    create: (_) => ThemeProvider(),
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

Future<GlobalKey> _pumpPage(WidgetTester tester, Widget page,
    {bool dark = false, Size size = _phoneSize, double textScale = 1}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
        key: key,
        child: MediaQuery(
          data: MediaQueryData(
              size: size, textScaler: TextScaler.linear(textScale)),
          child: _wrap(page, dark: dark),
        )),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 800));
  await tester.pump(const Duration(milliseconds: 100));
  return key;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GlassTesting.setUp(platform: TargetPlatform.iOS, iosMajorVersion: 18);
    SharedPreferences.setMockInitialValues({});
    await _loadFonts();
  });

  testWidgets('46 手账本书架首屏', (tester) async {
    final key =
        await _pumpPage(tester, BookshelfPage(initialBooks: _fakeBooks()));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('手账本'), findsWidgets);
    // 旧版工具入口已删除。
    expect(find.text('幕后工具'), findsNothing);
    expect(find.text('今日副驾'), findsNothing);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '46-journal-bookshelf.png');
  });

  testWidgets('47 手账自由拼贴编辑', (tester) async {
    final key =
        await _pumpPage(tester, JournalBookPage(book: _fakeBooks().first));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('编排'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('加东西'), findsOneWidget);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '47-journal-editor.png');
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
    final key =
        await _pumpPage(tester, LongCollagePage(book: _fakeBooks().first));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('分享长拼图'), findsWidgets);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '48-journal-long-collage.png');
  });

  testWidgets('50 我的（无旧工具入口）', (tester) async {
    final key =
        await _pumpPage(tester, const Scaffold(body: ProfilePageContent()));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('我的'), findsWidgets);
    expect(find.text('幕后工具 · 旧攻略功能都在这里'), findsNothing);
    expect(find.text('离线行程包'), findsNothing);
    expect(find.text('足迹与回忆'), findsNothing);
    expect(find.text('登录并云端同步'), findsNothing);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '50-profile-journal-only.png');
  });

  testWidgets('52 首次使用空书架', (tester) async {
    final key = await _pumpPage(tester, const BookshelfPage(initialBooks: []));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('选照片做第一页'), findsOneWidget);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '52-journal-first-use.png');
  });

  testWidgets('53 搜索找旧页', (tester) async {
    final key =
        await _pumpPage(tester, BookshelfPage(initialBooks: _fakeBooks()));
    await tester.enterText(find.byType(TextField).first, '大理');
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('找到的页'), findsOneWidget);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '53-journal-search.png');
  });

  testWidgets('54 深色暖纸书架', (tester) async {
    final key = await _pumpPage(
        tester, BookshelfPage(initialBooks: _fakeBooks()),
        dark: true);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('手账本'), findsWidgets);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '54-journal-bookshelf-dark.png');
  });

  testWidgets('55 窄屏大字体编辑器', (tester) async {
    final key = await _pumpPage(
        tester, JournalBookPage(book: _fakeBooks().first, initialEditing: true),
        size: const Size(320, 640), textScale: 1.3);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('加东西'), findsOneWidget);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '55-journal-editor-narrow-large.png');
  });

  testWidgets('56 加东西半屏浮层', (tester) async {
    final key = await _pumpPage(tester,
        JournalBookPage(book: _fakeBooks().first, initialEditing: true));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('加东西'));
    await tester.pumpAndSettle();
    expect(find.text('机器帮我编好看'), findsOneWidget);
    expect(find.text('爱心'), findsOneWidget);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '56-journal-add-sheet.png');
  });

  testWidgets('51 主页面三 tab', (tester) async {
    final key = await _pumpPage(tester, const MainPage());
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('手账本'), findsWidgets);
    expect(find.text('素材'), findsWidgets);
    expect(find.text('我的'), findsWidgets);
    while (tester.takeException() != null) {}
    await _capture(tester, key, '51-main-journal-tabs.png');
  });
}
