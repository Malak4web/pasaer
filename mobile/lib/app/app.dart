import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/notifications/push_notification_service.dart';
import 'router/app_router.dart';
import 'theme/theme_provider.dart';

class BasaerApp extends ConsumerStatefulWidget {
  const BasaerApp({super.key});

  @override
  ConsumerState<BasaerApp> createState() => _BasaerAppState();
}

class _BasaerAppState extends ConsumerState<BasaerApp> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      PushNotificationService.instance.init(ref.read(apiClientProvider));
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final theme = ref.watch(currentThemeDataProvider);

    return MaterialApp.router(
      title: 'بصائر',
      debugShowCheckedModeBanner: false,
      theme: theme,
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG'), Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      builder: (context, child) {
        if (!kIsWeb || child == null) return child ?? const SizedBox.shrink();
        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth <= 520) return child;
            return Container(
              color: const Color(0xFF0E1614),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Container(
                width: 412,
                height: constraints.maxHeight.clamp(680, 860),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(36),
                  border: Border.all(color: const Color(0xFF2B3D37), width: 6),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 40,
                      offset: Offset(0, 18),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: child,
              ),
            );
          },
        );
      },
    );
  }
}
