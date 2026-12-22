import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'providers/calendar_provider.dart';
import 'screens/month_screen.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => CalendarProvider()..load(),
      child: const HagioCalendarApp(),
    ),
  );
}

class HagioCalendarApp extends StatelessWidget {
  const HagioCalendarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'hagioCalender',
      debugShowCheckedModeBanner: false,
      themeMode: switch (context.watch<CalendarProvider>().theme.brightness) {
        null => ThemeMode.system,
        Brightness.dark => ThemeMode.dark,
        Brightness.light => ThemeMode.light,
      },
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      locale: const Locale('ko', 'KR'),
      supportedLocales: const [Locale('ko', 'KR'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // 휴대폰 글꼴 크기 대신 앱 안의 글씨 크기 설정을 사용
      builder: (context, child) {
        final scale = context.watch<CalendarProvider>().textScale;
        return MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        );
      },
      home: const MonthScreen(),
    );
  }
}
