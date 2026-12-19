import '../../core/sim/match_result.dart';

/// What the match feed says about an event.
String narrate(MatchEvent event) => switch (event.type) {
  MatchEventType.kickOff => 'KICK-OFF',
  MatchEventType.goal => 'GOAL',
  MatchEventType.save => 'SAVED',
  MatchEventType.miss => 'WIDE',
  MatchEventType.card => 'BOOKED',
  MatchEventType.halfTime => 'HALF TIME',
  MatchEventType.fullTime => 'FULL TIME',
};
