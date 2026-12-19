import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'router/app_router.dart';
import 'theme/parivartan_theme.dart';

class ParivartanApp extends ConsumerWidget {
  const ParivartanApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'PARIVARTAN',
      debugShowCheckedModeBanner: false,
      theme: buildParivartanTheme(),
      routerConfig: router,
    );
  }
}
