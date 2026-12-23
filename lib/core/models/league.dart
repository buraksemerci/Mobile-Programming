import 'club.dart';
import 'league_cup.dart';

/// A club in a league and what it has done there.
class LeagueMember {
  LeagueMember(this.uid, this.club);

  final String uid;
  final Club club;
  int won = 0, drawn = 0, lost = 0, scored = 0, conceded = 0;

  int get played => won + drawn + lost;
  int get points => won * 3 + drawn;
  int get difference => scored - conceded;
}

/// A match between two members.
class LeagueResult {
  const LeagueResult({
    required this.match,
    required this.room,
    required this.home,
    required this.away,
    required this.homeGoals,
    required this.awayGoals,
    this.isHomeWinner,
    this.cup,
    this.at = 0,
  });

  /// The match of the room it was played in; it counts once.
  final String match, room;

  /// The members who opened and joined the room.
  final String home, away;
  final int homeGoals, awayGoals;

  /// Who went through when it was level after extra time.
  final bool? isHomeWinner;

  /// The cup it was played for; it does not count in the table.
  final String? cup;
  final int at;

  /// Null after a draw.
  String? get winner => homeGoals != awayGoals
      ? (homeGoals > awayGoals ? home : away)
      : switch (isHomeWinner) {
          null => null,
          final isHome => isHome ? home : away,
        };
}

class LeagueMessage {
  const LeagueMessage({
    required this.id,
    required this.uid,
    required this.text,
    required this.at,
  });

  static const maxLength = 120;

  final String id, uid, text;
  final int at;
}

/// What the chat tells of a cup: that it was founded or drawn, or who won it.
class CupNews {
  const CupNews(this.cup, this.at, {this.by});

  /// Said in the chat by the phone of who drew or won the cup. The league
  /// keeps only its last cup, but every message.
  static String drawn(String cup) => '🎲#$cup';
  static String won(String cup) => '🏆#$cup';
  static final _words = RegExp(r'^(🎲|🏆)#(\S{1,40})$', unicode: true);

  /// Whether it was won, and which cup; null for what people say.
  static (bool, String)? parse(String text) =>
      switch (_words.firstMatch(text)) {
        null => null,
        final match => (match[1] == '🏆', match[2]!),
      };

  final LeagueCup cup;
  final int at;

  /// Whose news it is.
  final String? by;
}

/// [from] waits in [room] for whoever comes first.
class LeagueCall {
  const LeagueCall({
    required this.from,
    required this.room,
    required this.at,
    this.to,
  });

  final String from, room;
  final int at;

  /// The rival of a cup match, the only one who can come.
  final String? to;
}

/// A league of friends as this phone sees it.
class League {
  League({
    required this.code,
    required this.name,
    required this.me,
    required Map<String, Club> clubs,
    List<LeagueResult> results = const [],
    List<LeagueMessage> messages = const [],
    this.calls = const [],
    this.cup,
  }) : _told = {
         for (final message in messages)
           if (CupNews.parse(message.text) case (true, final id)?) id,
       },
       table = _table(clubs, results.where((r) => r.cup == null)),
       feed = [
         for (final message in messages)
           if (CupNews.parse(message.text) == null) message,
         ...results,
         ...calls,
         ..._news(cup, messages, results),
       ]..sort((a, b) => _at(a).compareTo(_at(b)));

  static const codeLength = 5, maxMembers = 20;
  static const minNameLength = 3, maxNameLength = 20;

  final String code, name;

  /// My id among the members.
  final String me;

  /// The leader first.
  final List<LeagueMember> table;

  /// Every [LeagueMessage], [LeagueResult], [LeagueCall] and [CupNews], the
  /// oldest first.
  final List<Object> feed;
  final List<LeagueCall> calls;

  /// The won cups that the chat has been told.
  final Set<String> _told;
  final LeagueCup? cup;

  static int _at(Object item) => switch (item) {
    LeagueMessage(:final at) => at,
    LeagueResult(:final at) => at,
    LeagueCall(:final at) => at,
    CupNews(:final at) => at,
    _ => 0,
  };

  /// Every cup that was won, and the one that is on.
  static List<CupNews> _news(
    LeagueCup? cup,
    List<LeagueMessage> messages,
    List<LeagueResult> results,
  ) {
    final news = <String, CupNews>{};
    LeagueMessage? draw;
    for (final message in messages) {
      final words = CupNews.parse(message.text);
      if (words == null) continue;
      final (isWon, id) = words;
      if (!isWon) {
        if (id == cup?.id) draw = message;
      } else if (!news.containsKey(id)) {
        final past = LeagueCup.past(id, results, at: message.at);
        if (past.winner == null) continue;
        news[id] = CupNews(past, message.at, by: message.uid);
      }
    }
    if (cup != null && !news.containsKey(cup.id)) {
      if (cup.winner case final winner?) {
        news[cup.id] = CupNews(
          cup,
          cup.rounds.last.single.result!.at,
          by: winner,
        );
      } else if (!cup.isDone) {
        news[cup.id] = CupNews(cup, draw?.at ?? cup.at, by: cup.owner);
      }
    }
    return news.values.toList();
  }

  bool isCupTold(String id) => _told.contains(id);

  /// Whether something came from somebody else after [seen].
  bool hasNews(int seen) => feed.any(
    (item) =>
        _at(item) > seen &&
        switch (item) {
          LeagueMessage(:final uid) => uid != me,
          LeagueResult(:final home, :final away) => home != me && away != me,
          LeagueCall(:final from, :final to) =>
            from != me && (to == null || to == me),
          CupNews(:final by) => by != me,
          _ => false,
        },
  );

  int get lastAt => feed.isEmpty ? 0 : _at(feed.last);

  /// The match [uid] waits for.
  LeagueCall? callOf(String uid) {
    for (final call in calls) {
      if (call.from == uid) return call;
    }
    return null;
  }

  LeagueMember? member(String uid) {
    for (final member in table) {
      if (member.uid == uid) return member;
    }
    return null;
  }

  static List<LeagueMember> _table(
    Map<String, Club> clubs,
    Iterable<LeagueResult> results,
  ) {
    final members = {
      for (final MapEntry(key: uid, value: club) in clubs.entries)
        uid: LeagueMember(uid, club),
    };
    void add(String uid, int scored, int conceded) {
      final member = members[uid];
      if (member == null) return;
      member
        ..scored += scored
        ..conceded += conceded;
      scored > conceded
          ? member.won++
          : scored == conceded
          ? member.drawn++
          : member.lost++;
    }

    for (final result in results) {
      add(result.home, result.homeGoals, result.awayGoals);
      add(result.away, result.awayGoals, result.homeGoals);
    }
    int order(LeagueMember a, LeagueMember b) {
      for (final by in [
        b.points.compareTo(a.points),
        b.difference.compareTo(a.difference),
        b.scored.compareTo(a.scored),
        a.club.name.compareTo(b.club.name),
      ]) {
        if (by != 0) return by;
      }
      return a.uid.compareTo(b.uid);
    }

    return members.values.toList()..sort(order);
  }
}
