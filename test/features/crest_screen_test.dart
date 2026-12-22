import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/app/widgets/club_crest.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/features/team/club_screen.dart';
import 'package:football_blind_draft/features/team/crest_screen.dart';

import '../test_app.dart';

void main() {
  /// Lets the parts of a screen come in or go back.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  void useScreen(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  /// The two screens lie on top of each other: look only in the editor.
  Finder inEditor(Finder finder) =>
      find.descendant(of: find.byType(CrestScreen), matching: finder);

  /// The big crest at the top of the editor.
  CrestDesign shown(WidgetTester tester) => tester
      .widget<ClubCrest>(inEditor(find.byType(ClubCrest)).first)
      .club
      .crest;

  const crest = CrestDesign(
    CrestShape.shield,
    CrestPattern.halves,
    ClubKit.navyRed,
    CrestIcon.star,
  );

  test('copyWith changes only the given part and survives JSON', () {
    expect(
      crest.copyWith(shape: CrestShape.round),
      const CrestDesign(
        CrestShape.round,
        CrestPattern.halves,
        ClubKit.navyRed,
        CrestIcon.star,
      ),
    );
    expect(
      crest.copyWith(pattern: CrestPattern.sash),
      const CrestDesign(
        CrestShape.shield,
        CrestPattern.sash,
        ClubKit.navyRed,
        CrestIcon.star,
      ),
    );
    expect(
      crest.copyWith(kit: ClubKit.tealGold),
      const CrestDesign(
        CrestShape.shield,
        CrestPattern.halves,
        ClubKit.tealGold,
        CrestIcon.star,
      ),
    );
    expect(
      crest.copyWith(icon: CrestIcon.bolt),
      const CrestDesign(
        CrestShape.shield,
        CrestPattern.halves,
        ClubKit.navyRed,
        CrestIcon.bolt,
      ),
    );
    expect(crest.copyWith(), crest);

    final changed = crest.copyWith(
      shape: CrestShape.banner,
      kit: ClubKit.purpleGold,
    );
    expect(CrestDesign.fromJson(changed.toJson()), changed);
  });

  test('400 random crests use every shape, pattern, colour and icon', () {
    final random = Random(1);
    final crests = [for (var i = 0; i < 400; i++) CrestDesign.random(random)];
    expect({for (final c in crests) c.shape}, CrestShape.values.toSet());
    expect({for (final c in crests) c.pattern}, CrestPattern.values.toSet());
    expect({for (final c in crests) c.kit}, ClubKit.values.toSet());
    expect({for (final c in crests) c.icon}, CrestIcon.values.toSet());
  });

  for (final (name, size) in [
    ('iPhone 17', const Size(402, 874)),
    ('small phone', const Size(360, 640)),
  ]) {
    testWidgets('on a $name the designed crest is saved with the club', (
      tester,
    ) async {
      useScreen(tester, size);
      final semantics = tester.ensureSemantics();
      Club? saved;
      await tester.pumpWidget(testApp(ClubScreen(onSaved: (c) => saved = c)));
      await tester.pump();
      await settle(tester);

      await tester.enterText(find.byType(TextField).first, 'Kuzey Boğaz SK');
      await tester.pump();
      // On a small phone the button is below the screen and not built yet.
      await tester.scrollUntilVisible(
        find.text('DESIGN YOUR CREST'),
        100,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pump();
      await tester.tap(find.text('DESIGN YOUR CREST'));
      await settle(tester);
      expect(find.byType(CrestScreen), findsOneWidget);
      expect(tester.takeException(), isNull);

      // The third option of each tab.
      for (final (tab, option) in [
        ('SHAPE', CrestShape.values[2].name),
        ('PATTERN', CrestPattern.values[2].name),
        ('COLOURS', ClubKit.values[2].name),
        ('ICON', CrestIcon.values[2].name),
      ]) {
        await tester.tap(inEditor(find.text(tab)));
        await tester.pump(const Duration(milliseconds: 200));
        await tester.tap(inEditor(find.bySemanticsLabel(option)));
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('DONE'));
      await settle(tester);
      expect(find.byType(CrestScreen), findsNothing);

      await tester.tap(find.text('SAVE CLUB'));
      await settle(tester);
      expect(
        saved?.crest,
        CrestDesign(
          CrestShape.values[2],
          CrestPattern.values[2],
          ClubKit.values[2],
          CrestIcon.values[2],
        ),
      );
      semantics.dispose();
    });
  }

  testWidgets('the dice gives a new crest every time', (tester) async {
    await tester.pumpWidget(
      testApp(CrestScreen(club: botClubs.first, random: Random(3))),
    );
    await tester.pump();
    await settle(tester);

    var last = shown(tester);
    expect(last, botClubs.first.crest);
    for (var i = 0; i < 10; i++) {
      await tester.tap(find.byKey(const ValueKey('dice')));
      await tester.pump(const Duration(milliseconds: 300));
      final next = shown(tester);
      expect(next, isNot(last));
      last = next;
    }
  });
}
