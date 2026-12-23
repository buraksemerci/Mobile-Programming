import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/league.dart';
import 'package:football_blind_draft/core/models/league_cup.dart';

void main() {
  LeagueResult result(String match, String home, String away, int h, int a) =>
      LeagueResult(
        match: match,
        room: 'R',
        home: home,
        away: away,
        homeGoals: h,
        awayGoals: a,
      );

  test('the table counts three points and one, then goals', () {
    final league = League(
      code: 'KLMNP',
      name: 'Lig',
      me: 'a',
      clubs: {
        for (final (i, uid) in ['a', 'b', 'c', 'd'].indexed) uid: botClubs[i],
      },
      results: [
        result('1', 'a', 'b', 2, 1),
        result('2', 'c', 'a', 3, 0),
        result('3', 'b', 'c', 1, 1),
        // Somebody who has left since: it still counts for the other.
        result('4', 'x', 'b', 0, 2),
      ],
    );
    expect([for (final m in league.table) m.uid], ['c', 'b', 'a', 'd']);
    final (c, b, a) = (league.table[0], league.table[1], league.table[2]);
    expect((c.played, c.won, c.drawn, c.points, c.difference), (2, 1, 1, 4, 3));
    expect((b.played, b.lost, b.points, b.difference), (3, 1, 4, 1));
    expect((a.points, a.difference), (3, -2));
    expect(league.table[3].played, 0);
  });

  LeagueCup cup(int size, [List<LeagueResult> results = const []]) {
    final order = [for (var i = 0; i < size; i++) '$i'];
    return LeagueCup(
      id: 'cup',
      owner: '0',
      players: order,
      order: order,
      results: results,
    );
  }

  LeagueResult tie(String home, String away, int h, int a, {bool? pens}) =>
      LeagueResult(
        match: '$home$away',
        room: 'R',
        home: home,
        away: away,
        homeGoals: h,
        awayGoals: a,
        isHomeWinner: pens,
        cup: 'cup',
      );

  test('every size of cup ends with one winner', () {
    for (var size = 2; size <= 8; size++) {
      final results = <LeagueResult>[];
      var now = cup(size, results);
      expect(
        {
          for (final tie in now.rounds.first) ...[tie.home, tie.away],
        }..remove(null),
        hasLength(size),
      );
      while (now.winner == null) {
        final open = now.rounds.expand((r) => r).firstWhere((t) => t.isOpen);
        results.add(tie(open.home!, open.away!, 1, 0));
        now = cup(size, results);
      }
      // The draw is forgotten with the next cup; the matches still tell it.
      final past = LeagueCup.past('cup', [
        for (final (i, r) in results.indexed)
          LeagueResult(
            match: r.match,
            room: r.room,
            home: r.home,
            away: r.away,
            homeGoals: r.homeGoals,
            awayGoals: r.awayGoals,
            cup: r.cup,
            at: i,
          ),
      ]);
      expect(past.winner, now.winner);
      expect(
        [for (final round in past.rounds) round.length],
        [for (final round in now.rounds) round.length],
        reason: '$size players',
      );
      expect(
        {
          for (final tie in past.rounds.first) ...[tie.home, tie.away],
        }..remove(null),
        hasLength(size),
      );
      // Everybody but the winner loses once.
      expect(results, hasLength(size - 1), reason: '$size players');
    }
  });

  test('penalties decide a level tie, whoever opened the room', () {
    final now = cup(4, [tie('2', '0', 1, 1, pens: true), tie('1', '3', 0, 2)]);
    expect([for (final t in now.rounds.first) t.winner], ['2', '3']);
    expect(now.rounds.first.first.goals('0'), 1);
    expect((now.nextOf('2')!.rivalOf('2'), now.nextOf('0')), ('3', null));
    expect(now.winner, isNull);
  });

  test('cup matches stay out of the table but in the feed', () {
    final league = League(
      code: 'KLMNP',
      name: 'Lig',
      me: '0',
      clubs: {'0': botClubs[0], '1': botClubs[1]},
      results: [tie('0', '1', 2, 0)],
    );
    expect(league.table.first.played, 0);
    expect(league.feed.single, isA<LeagueResult>());
  });
}
