import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'screens/main/main_page.dart';
import 'screens/splash/splash_page.dart';
import 'theme/app_tokens.dart';

class AppRouter {
  static GoRouter createRouter() {
    return GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const SplashPage(),
        ),
        GoRoute(
          path: '/main',
          builder: (context, state) => const MainPage(),
        ),
      ],
      errorBuilder: (context, state) => Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(CupertinoIcons.exclamationmark_circle,
                  size: 64, color: context.tokens.inkHint),
              const SizedBox(height: 16),
              const Text('页面未找到',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => context.go('/main'),
                child: const Text('返回手账本'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
