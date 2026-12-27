import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/theme/motion_tokens.dart';
import 'package:travelcraft/theme/paper_tokens.dart';

void main() {
  group('暖纸令牌', () {
    test('浅色暖纸底、深色深纸底，墨字对比度达标', () {
      double contrast(Color a, Color b) {
        final la = a.computeLuminance(), lb = b.computeLuminance();
        final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
        return (hi + 0.05) / (lo + 0.05);
      }

      for (final p in [PaperTokens.light, PaperTokens.dark]) {
        expect(contrast(p.inkWarm, p.paper), greaterThanOrEqualTo(4.5));
        expect(contrast(p.inkWarm, p.paperCard), greaterThanOrEqualTo(4.5));
        // 小字对比度双端口径 ≥4.5：次字对纸底/卡纸都达标。
        expect(
            contrast(p.inkWarmSecondary, p.paper), greaterThanOrEqualTo(4.5));
        expect(contrast(p.inkWarmSecondary, p.paperCard),
            greaterThanOrEqualTo(4.5));
        expect(contrast(PaperTokens.polaroidMuted, p.polaroid),
            greaterThanOrEqualTo(4.5));
        expect(p.tapeColors.length, 6);
        expect(p.tape(0).a, closeTo(0.55, 0.01));
      }
      expect(PaperTokens.light.paper, const Color(0xFFF7F2E9));
      // 深色小字点缀色对纸底 ≥4.5（folio/注脚小字在用）。
      final d = PaperTokens.dark;
      for (final c in [d.terracotta, d.brass, d.olive, d.vermilion]) {
        expect(contrast(c, d.paper), greaterThanOrEqualTo(4.5));
      }
    });

    test('拼贴语法与 folio 编号', () {
      expect(CollageGrammar.tiltsDeg.every((d) => d.abs() <= 5), isTrue);
      expect(Folio.bookNo(0), 'No.01');
      expect(Folio.pageNo(1, 8), 'P.2 / 8');
    });
  });

  group('动效校准', () {
    test('spring <300ms，全部 UI 时长封顶 300ms', () {
      expect(MotionTokens.spring.inMilliseconds, lessThan(300));
      expect(MotionTokens.page.inMilliseconds, lessThanOrEqualTo(300));
      expect(MotionTokens.press.inMilliseconds, inInclusiveRange(100, 150));
    });

    testWidgets('减少动态更温和不全关：时长压缩但非零', (tester) async {
      late Duration d;
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(builder: (context) {
            d = MotionTokens.duration(context, MotionTokens.spring);
            return const SizedBox();
          }),
        ),
      ));
      expect(d, greaterThan(Duration.zero));
      expect(d, lessThan(MotionTokens.spring));
    });
  });
}
