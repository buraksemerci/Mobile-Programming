import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:football_blind_draft/core/models/club.dart';
import 'package:football_blind_draft/core/models/club_stats.dart';
import 'package:football_blind_draft/core/models/match_record.dart';
import 'package:football_blind_draft/core/models/side.dart';
import 'package:football_blind_draft/core/sim/engine/match_engine.dart';
import 'package:football_blind_draft/core/sim/match_result.dart';

void main() {
  MatchRecord match(
    int goals,
    int conceded, {
    (int, int) penalties = (0, 0),
    Side? mySide,
    MatchResult? result,
  }) => MatchRecord(
    opponent: botClubs.first,
    goals: goals,
    conceded: conceded,
    penalties: penalties.$1,
    penaltiesConceded: penalties.$2,
    isWon: goals > conceded || penalties.$1 > penalties.$2,
    playedAt: DateTime(2026, 12, 22),
    mySide: mySide,
    result: result,
  );

  Map<String, dynamic> throughJson(MatchRecord match) =>
      jsonDecode(jsonEncode(match)) as Map<String, dynamic>;

  test('a club without matches has no numbers', () {
    final stats = ClubStats.of([]);
    expect(stats.goalsPerMatch, 0);
    expect(stats.cleanSheets, 0);
    expect(stats.longestRun, 0);
    expect(stats.biggestWin, isNull);
    expect(stats.form, isEmpty);
  });

  test('the numbers of seven matches', () {
    final stats = ClubStats.of([
      match(1, 1),
      match(4, 1),
      match(3, 0),
      match(2, 2, penalties: (4, 3)),
      match(0, 1),
      match(1, 0),
      match(0, 0),
    ]);
    expect(stats.goalsPerMatch, closeTo(11 / 7, 1e-9));
    expect(stats.cleanSheets, 3);
    expect(stats.longestRun, 3);
    expect(stats.biggestWin, (4, 1));
    expect(stats.form, [
      Outcome.loss,
      Outcome.win,
      Outcome.win,
      Outcome.win,
      Outcome.draw,
    ]);
  });

  test('a win on penalties is not the biggest win', () {
    final stats = ClubStats.of([match(2, 2, penalties: (4, 3))]);
    expect(stats.biggestWin, isNull);
    expect(stats.longestRun, 1);
  });

  test('a record keeps the details of its match, not the recording', () {
    final json = throughJson(
      match(
        2,
        2,
        penalties: (1, 0),
        mySide: Side.away,
        result: MatchResult(
          events: const [
            MatchEvent(0, MatchEventType.kickOff),
            MatchEvent(
              45,
              MatchEventType.goal,
              side: Side.away,
              playerId: 'a',
              assistId: 'b',
              extra: 2,
            ),
            MatchEvent(
              60,
              MatchEventType.goal,
              side: Side.home,
              playerId: 'a',
              isOwnGoal: true,
            ),
            MatchEvent(90, MatchEventType.fullTime),
          ],
          penalties: const [
            PenaltyKick(Side.home, 'c', scored: false),
            PenaltyKick(Side.away, 'a', scored: true),
          ],
          periods: [Recording(1, const [])],
          stats: const {
            'shots': [3, 8],
            'possession': [47, 53],
          },
          star: const StarPlayer(
            id: 'a',
            side: Side.away,
            rating: 9,
            goals: 1,
            assists: 2,
            tackles: 3,
            saves: 4,
          ),
          strength: const {'a': .5},
        ),
      ),
    );
    final kept = json['result'] as Map<String, dynamic>;
    expect(kept.keys, unorderedEquals(['goals', 'penalties', 'stats', 'star']));

    final record = MatchRecord.fromJson(json);
    expect(record.hasDetails, isTrue);
    expect(record.mySide, Side.away);
    final result = record.result!;
    expect(result.events.map((e) => e.type), [
      MatchEventType.goal,
      MatchEventType.goal,
    ]);
    final goal = result.events.first;
    expect((goal.minute, goal.extra), (45, 2));
    expect((goal.side, goal.playerId, goal.assistId), (Side.away, 'a', 'b'));
    expect(result.events.last.isOwnGoal, isTrue);
    expect(result.penalties.map((kick) => (kick.side, kick.scored)), [
      (Side.home, false),
      (Side.away, true),
    ]);
    expect(result.winner, Side.away);
    expect(result.stats, {
      'shots': [3, 8],
      'possession': [47, 53],
    });
    final star = result.star!;
    expect((star.id, star.side, star.rating), ('a', Side.away, 9.0));
    expect((star.goals, star.assists, star.tackles, star.saves), (1, 2, 3, 4));
    expect(result.periods, isEmpty);
    expect(result.strength, isEmpty);
  });

  test('a record from before the details were kept still opens', () {
    final json = throughJson(match(2, 1));
    expect(json.containsKey('mySide'), isFalse);
    expect(json.containsKey('result'), isFalse);
    final record = MatchRecord.fromJson(json);
    expect(record.hasDetails, isFalse);
    expect((record.goals, record.conceded), (2, 1));
  });
}
