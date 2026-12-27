import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:travelcraft/models/journal_book.dart';
import 'package:travelcraft/screens/journal/journal_canvas.dart';
import 'package:travelcraft/screens/journal/journal_screens.dart';
import 'package:travelcraft/services/journal_book_store.dart';
import 'package:travelcraft/theme/app_themes.dart';

JournalBook _book() => JournalBook(
      id: 'b1',
      title: '大理三日',
      destination: '大理',
      updatedAt: DateTime(2026, 12, 26),
      pages: [
        const JournalPage(id: 'p1', elements: [
          CanvasElement(
              id: 'e1',
              type: CanvasElementType.text,
              content: '洱海边的风',
              x: 0.5,
              y: 0.5),
        ]),
        const JournalPage(id: 'p2', elements: [
          CanvasElement(
              id: 'e2',
              type: CanvasElementType.tag,
              content: '踩坑',
              x: 0.5,
              y: 0.5),
          CanvasElement(
              id: 'e3',
              type: CanvasElementType.text,
              content: '排队两小时',
              x: 0.5,
              y: 0.7),
        ]),
      ],
    );

Widget _wrap(Widget child) => MaterialApp(
      theme: AppThemes.lightTheme,
      home: child,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('首次使用空书架：选照片第一页/示例/空白三入口', (tester) async {
    await tester.pumpWidget(_wrap(const BookshelfPage(initialBooks: [])));
    await tester.pump();
    expect(find.text('选照片做第一页'), findsOneWidget);
    expect(find.text('先看示例'), findsOneWidget);
    expect(find.text('建空白本'), findsOneWidget);
  });

  testWidgets('新本子免填表：点一下直接进编排', (tester) async {
    await tester.pumpWidget(_wrap(BookshelfPage(initialBooks: [_book()])));
    await tester.pump();
    await tester.tap(find.text('新本子'));
    await tester.pumpAndSettle();
    expect(find.text('新的手账本'), findsNothing); // 无填表弹窗
    expect(find.text('加东西'), findsOneWidget); // 已在编排态
  });

  testWidgets('搜索找旧页并定位到那一页', (tester) async {
    await tester.pumpWidget(_wrap(BookshelfPage(initialBooks: [_book()])));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, '踩坑');
    await tester.pump();
    expect(find.text('找到的页'), findsOneWidget);
    await tester.tap(find.text('大理三日').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('P.2 / 2'), 120);
    expect(find.text('P.2 / 2'), findsOneWidget);
  });

  testWidgets('搜索可一键清掉回到最近几页', (tester) async {
    await tester.pumpWidget(_wrap(BookshelfPage(initialBooks: [_book()])));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, '踩坑');
    await tester.pump();
    expect(find.text('找到的页'), findsOneWidget);
    await tester.tap(find.byTooltip('清掉搜索'));
    await tester.pump();
    expect(find.text('最近几页'), findsOneWidget);
  });

  testWidgets('阅读态左右滑翻页', (tester) async {
    await tester.pumpWidget(_wrap(JournalBookPage(book: _book())));
    await tester.pump();
    await tester.scrollUntilVisible(find.text('P.1 / 2'), 120);
    expect(find.text('P.1 / 2'), findsOneWidget);
    await tester.fling(
        find.byType(JournalBookPage), const Offset(-300, 0), 800);
    await tester.pumpAndSettle();
    expect(find.text('P.2 / 2'), findsOneWidget);
  });

  testWidgets('编辑撤销后可重做', (tester) async {
    await tester.pumpWidget(
        _wrap(JournalBookPage(book: _book(), initialEditing: true)));
    await tester.pump();
    await tester.tap(find.text('加东西'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('好吃'));
    await tester.pumpAndSettle();
    expect(find.text('好吃'), findsOneWidget);
    await tester.tap(find.byTooltip('撤销'));
    await tester.pumpAndSettle();
    expect(find.text('好吃'), findsNothing);
    await tester.tap(find.byTooltip('重做'));
    await tester.pumpAndSettle();
    expect(find.text('好吃'), findsOneWidget);
  });

  testWidgets('书架 tag 纸签一点筛选', (tester) async {
    await tester.pumpWidget(_wrap(BookshelfPage(initialBooks: [_book()])));
    await tester.pump();
    await tester.tap(find.text('踩坑').first);
    await tester.pump();
    expect(find.text('找到的页'), findsOneWidget);
  });

  testWidgets('打开本子回到上次读到的页', (tester) async {
    SharedPreferences.setMockInitialValues({
      'journal_last_page_v1': '{"b1":1}',
    });
    await tester.pumpWidget(_wrap(JournalBookPage(book: _book())));
    await tester.pump();
    await tester.pump();
    await tester.scrollUntilVisible(find.text('P.2 / 2'), 120);
    expect(find.text('P.2 / 2'), findsOneWidget);
  });

  testWidgets('脱敏藏金额注脚与票根', (tester) async {
    const page = JournalPage(id: 'p1', elements: [
      CanvasElement(
          id: 'e1',
          type: CanvasElementType.text,
          content: '人均 ¥380',
          x: 0.5,
          y: 0.4),
      CanvasElement(
          id: 'e2',
          type: CanvasElementType.text,
          content: '洱海边的风',
          x: 0.5,
          y: 0.7),
    ]);
    await tester.pumpWidget(_wrap(const Scaffold(
        body: JournalCanvas(
            page: page, style: JournalBookStyle.collage, desensitized: true))));
    await tester.pump();
    expect(find.text('人均 ¥380'), findsNothing);
    expect(find.text('洱海边的风'), findsOneWidget);
  });

  testWidgets('脱敏藏中文数字金额，计数提示藏了几件', (tester) async {
    const page = JournalPage(id: 'p1', elements: [
      CanvasElement(
          id: 'e1',
          type: CanvasElementType.text,
          content: '住宿一千二',
          x: 0.5,
          y: 0.4),
      CanvasElement(
          id: 'e2',
          type: CanvasElementType.text,
          content: '洱海边的风',
          x: 0.5,
          y: 0.7),
    ]);
    await tester.pumpWidget(_wrap(const Scaffold(
        body: JournalCanvas(
            page: page, style: JournalBookStyle.collage, desensitized: true))));
    await tester.pump();
    expect(find.text('住宿一千二'), findsNothing);
    expect(find.text('洱海边的风'), findsOneWidget);

    final book = _book().copyWith(pages: [page]);
    await tester.pumpWidget(_wrap(LongCollagePage(book: book)));
    await tester.pump();
    expect(find.text('已藏 1 件票根/金额'), findsOneWidget);
  });

  testWidgets('编辑态不常驻分享钮（常驻可点 ≤8），阅读态有', (tester) async {
    await tester.pumpWidget(
        _wrap(JournalBookPage(book: _book(), initialEditing: true)));
    await tester.pump();
    expect(find.byTooltip('分享长拼图'), findsNothing);
    await tester.pumpWidget(
        _wrap(JournalBookPage(key: const ValueKey('read'), book: _book())));
    await tester.pump();
    expect(find.byTooltip('分享长拼图'), findsOneWidget);
  });

  testWidgets('示例本可生成且有两页', (tester) async {
    final book = JournalBookStore.exampleBook();
    expect(book.pages.length, 2);
    expect(book.allTags, contains('好吃'));
  });
}
