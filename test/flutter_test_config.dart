import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the real fonts, so that layout tests notice text that does not fit.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  const fonts = {
    'Anton': 'Anton-Regular.ttf',
    'Inter': 'Inter.ttf',
    'IBMPlexMono': 'IBMPlexMono-Medium.ttf',
  };
  for (final MapEntry(key: family, value: file) in fonts.entries) {
    final bytes = File('assets/fonts/$file').readAsBytesSync();
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
  }
  await testMain();
}
