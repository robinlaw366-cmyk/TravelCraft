import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('BoxShadow 只允许出现在阴影令牌与时间线脉冲光晕', () {
    final offenders = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final path = entity.path.replaceAll('\\', '/');
      if (path == 'lib/theme/app_tokens.dart' ||
          path == 'lib/theme/design_tokens.dart' ||
          path.endsWith('winding_timeline.dart')) {
        continue;
      }
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (lines[i].contains('BoxShadow(')) {
          offenders.add('$path:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty, reason: '内联阴影会绕过令牌上限，请改用描边/材质或令牌：$offenders');
  });

  test('Material elevation 全部为 0', () {
    final offenders = <String>[];
    final pattern = RegExp(r'elevation:\s*([0-9]+(?:\.[0-9]+)?)');
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final match = pattern.firstMatch(lines[i]);
        if (match != null && double.parse(match.group(1)!) != 0) {
          offenders.add('${entity.path}:${i + 1}');
        }
      }
    }
    expect(offenders, isEmpty,
        reason: '非零 elevation 会产生 Material 投影：$offenders');
  });
}
