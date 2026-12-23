import 'dart:math';
import 'dart:ui';

import '../../app/widgets/squad_card.dart';
import '../../core/models/side.dart';
import 'widgets.dart';

/// Where a card of a fan lies: its centre and how far it is turned.
typedef FanPlace = ({Offset center, double angle});

/// Where everything lies on the table: the opponent at the top, the card in
/// the middle, me at the bottom. Each squad is a fan tucked under its crest
/// that opens towards the middle.
class TableLayout {
  TableLayout(this.size, this.me);

  static const margin = 20.0;
  static const headerHeight = 40.0;
  static const statusHeight = 38.0;
  static const crestSize = Size(56, 64);

  /// The cards turn around a point behind the crest, like a hand of cards.
  static const _pivotBehindCrest = 36.0;
  static const _fanRadius = 158.0;
  static const _fanStep = 17 * pi / 180;

  /// As wide as six cards, so the club's coins stay free; more cards lie closer
  /// together.
  static const _fanWidth = 5 * _fanStep;

  /// From the crest to the furthest card corner, which lies a little beyond
  /// the radius.
  static final _fanHeight =
      sqrt(pow(_fanRadius, 2) + pow(SquadCard.size.width / 2, 2)) -
      _pivotBehindCrest;

  /// How many face-down cards show under the open one.
  static const deckDepth = 4;
  static const deckOffset = Offset(4, 3);

  /// How far the card leans towards the side that would get it.
  static const lean = 8.0;

  /// Width and height of the large card as it is designed.
  static const cardSize = Size(353, 283);

  final Size size;
  final Side me;

  double get _width => size.width - 2 * margin;

  /// 1 when [side] opens its fan downwards, -1 when upwards.
  double _opens(Side side) => side == me ? -1 : 1;

  Rect get header => const Offset(margin, 0) & Size(_width, headerHeight);

  Rect get bidBar =>
      Offset(margin, size.height - BidBar.height) & Size(_width, BidBar.height);

  Rect crest(Side side) => Rect.fromCenter(
    center: Offset(
      size.width / 2,
      side == me
          ? bidBar.top - 10 - crestSize.height / 2
          : crestSize.height / 2,
    ),
    width: crestSize.width,
    height: crestSize.height,
  );

  /// Club code on the left and coins on the right of the crest.
  Rect clubInfo(Side side) => Rect.fromLTWH(
    margin,
    side == me ? crest(side).center.dy - 18 : headerHeight + 8,
    _width,
    40,
  );

  /// The edge of the fan that is nearest to the middle of the table.
  double _fanEdge(Side side) =>
      crest(side).center.dy + _opens(side) * _fanHeight;

  /// The place of card [index] in a fan of [count] cards. The fan is always
  /// centred on the crest; a fractional [count] is a fan that is opening.
  FanPlace fan(Side side, int index, double count) {
    final step = min(_fanStep, _fanWidth / max(1, count - 1));
    final turn = (index - (count - 1) / 2) * step;
    final pivot =
        crest(side).center - Offset(0, _opens(side) * _pivotBehindCrest);
    final reach = _fanRadius - SquadCard.size.height / 2;
    return (
      center: pivot + Offset(sin(turn), _opens(side) * cos(turn)) * reach,
      angle: -_opens(side) * turn,
    );
  }

  /// Everything between the two fans.
  Rect get middle => Rect.fromLTRB(
    margin,
    _fanEdge(me.other),
    size.width - margin,
    _fanEdge(me),
  );

  Rect get status =>
      Offset(margin, middle.bottom - 2 - statusHeight) &
      Size(_width, statusHeight);

  /// The open card before it leans to a side.
  Rect get card {
    final deckSpace = deckOffset.dx * deckDepth;
    final space = Size(
      _width - 2 * TimerFrame.thickness - deckSpace,
      status.top - middle.top - 2 * (lean + TimerFrame.thickness + 2),
    );
    final scale = min(
      space.width / cardSize.width,
      space.height / cardSize.height,
    );
    return Rect.fromCenter(
      center: Offset(
        (size.width - deckSpace) / 2,
        (middle.top + status.top) / 2,
      ),
      width: cardSize.width * scale,
      height: cardSize.height * scale,
    );
  }

  /// The place of face-down [card], [depth] cards under the open one, as if it
  /// had been dropped on the table: turned a few degrees and pushed a little,
  /// the same on both phones.
  ({Rect rect, double angle}) deck(int card, int depth) => (
    rect: this.card.shift(
      deckOffset * depth.toDouble() +
          Offset(
            ((card * 53) % 13 - 6).toDouble(),
            ((card * 29) % 11 - 5).toDouble(),
          ),
    ),
    angle: ((card * 37) % 19 - 9) * pi / 180,
  );

  /// Offset of the card when [side] would get it.
  Offset leanTo(Side side) => Offset(0, -_opens(side) * lean);
}
