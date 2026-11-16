import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'pages/app_shell_page.dart';
import 'theme/app_theme.dart';

class AiProductPublisherApp extends StatelessWidget {
  const AiProductPublisherApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI 智能商品生成与发布',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      scrollBehavior: const _AppScrollBehavior(),
      home: const AppShellPage(),
    );
  }
}

class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    // The page uses a single explicit viewport scrollbar on the far right.
    return child;
  }
}
