import 'package:flutter/widgets.dart';

import '../core/models/player_card.dart';
import '../core/models/tactic.dart';
import '../l10n/app_text.dart';

export '../l10n/app_text.dart';

extension TextOf on BuildContext {
  /// Everything the app says, in the language of the player.
  AppText get text => AppText.of(this);
}

extension GameWords on AppText {
  String tactic(Tactic tactic) => switch (tactic) {
    Tactic.press => press,
    Tactic.possession => possession,
    Tactic.counter => counter,
  };

  String style(PlayStyle style) => switch (style) {
    PlayStyle.fast => fast,
    PlayStyle.technical => technical,
    PlayStyle.physical => physical,
    PlayStyle.leader => leader,
  };
}
