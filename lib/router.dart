import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'screens/splash/splash_page.dart';
import 'screens/auth/login_page_v2.dart';
import 'screens/main/main_page.dart';
import 'screens/guide/guide_detail_page.dart';
import 'theme/app_tokens.dart';

class AppRouter {
  static GoRouter createRouter() {
    return GoRouter(
      initialLocation: '/',
      routes: [
        // 启动页
        GoRoute(
          path: '/',
          builder: (context, state) => const SplashPage(),
        ),
        // 登录页
        GoRoute(
          path: '/login',
          builder: (context, state) => const LoginPageV2(),
        ),
        // 主页面 (带底部导航)
        GoRoute(
          path: '/main',
          builder: (context, state) => const MainPage(),
        ),
        // 攻略详情
        GoRoute(
          path: '/guide/:id',
          builder: (context, state) {
            final id = state.pathParameters['id']!;
            return GuideDetailPage(guideId: id);
          },
        ),
      ],
      errorBuilder: (context, state) => Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(CupertinoIcons.exclamationmark_circle,
                  size: 64, color: context.tokens.inkHint),
              SizedBox(height: 16),
              Text(
                '页面未找到',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Text(
                '${state.error}',
                style: TextStyle(color: context.tokens.inkHint),
              ),
              SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => context.go('/main'),
                child: Text('返回首页'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
