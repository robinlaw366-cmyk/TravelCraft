// Smoke tests for shared widgets.
//
// (Previously this was the Flutter template counter test referencing a
// non-existent MyApp, which broke `flutter test` compilation.)

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travelcraft/widgets/common/empty_widget.dart';

void main() {
  testWidgets('EmptyWidget shows its message', (WidgetTester tester) async {
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (context, child) => const MaterialApp(
          home: Scaffold(body: EmptyWidget(message: '还没有攻略')),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('还没有攻略'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.tray), findsOneWidget);
  });
}
