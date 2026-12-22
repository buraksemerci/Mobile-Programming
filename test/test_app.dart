import 'package:flutter/material.dart';
import 'package:football_blind_draft/app/text.dart';
import 'package:football_blind_draft/app/theme.dart';

/// [home] with the theme and words of the app, in English.
Widget testApp(Widget home, {GlobalKey<NavigatorState>? navigatorKey}) =>
    MaterialApp(
      theme: buildTheme(),
      locale: const Locale('en'),
      localizationsDelegates: AppText.localizationsDelegates,
      supportedLocales: AppText.supportedLocales,
      navigatorKey: navigatorKey,
      home: home,
    );
