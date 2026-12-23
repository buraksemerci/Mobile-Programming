import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/models/club.dart';
import '../theme.dart';

/// A club crest drawn from its parts: shape, pattern, kit, icon and code.
class ClubCrest extends StatelessWidget {
  const ClubCrest(this.club, {super.key, this.hasEdge = false});

  /// Width divided by height.
  static const aspectRatio = 120 / 140;

  final Club club;

  /// A light edge, so the crest stands out from what lies under it.
  final bool hasEdge;

  @override
  Widget build(BuildContext context) => Semantics(
    label: club.name,
    excludeSemantics: true,
    child: FittedBox(
      child: SizedBox(
        width: 120,
        height: 140,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            SvgPicture.string(
              _svg(club.crest, hasEdge: hasEdge),
              allowDrawingOutsideViewBox: true,
            ),
            Positioned(
              left: 22,
              right: 22,
              top: 91,
              height: 22,
              child: FittedBox(
                child: Text(
                  club.code,
                  style: FbdText.titleM.copyWith(
                    height: 1,
                    color: FbdColors.paper,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

String _hex(int color) =>
    '#${(color & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// The crest on a 120 x 140 canvas, without its code.
String _svg(CrestDesign crest, {required bool hasEdge}) {
  final shape = _shapePath(crest.shape);
  final ink = _hex(FbdColors.ink.toARGB32());
  final paper = _hex(FbdColors.paper.toARGB32());
  final edge = _hex(FbdColors.raised.toARGB32());
  final second = _hex(crest.kit.secondary);
  final pattern = switch (crest.pattern) {
    CrestPattern.solid => '',
    CrestPattern.halves => 'M60 0H120V140H60Z',
    CrestPattern.stripes =>
      'M22 0H38V140H22Z M52 0H68V140H52Z M82 0H98V140H82Z',
    CrestPattern.sash => 'M0 22L22 0L120 118L98 140Z',
  };
  final medallionY = crest.shape == CrestShape.diamond ? 56 : 50;
  final (center, icon) = _icon(crest.icon);
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 140">'
      '<defs><clipPath id="shape"><path d="$shape"/></clipPath></defs>'
      '${hasEdge ? '<path d="$shape" fill="$edge" stroke="$edge" '
                'stroke-width="18" stroke-linejoin="round"/>' : ''}'
      '<g clip-path="url(#shape)">'
      '<path d="M0 0H120V140H0Z" fill="${_hex(crest.kit.primary)}"/>'
      '${pattern.isEmpty ? '' : '<path d="$pattern" fill="$second"/>'}'
      // Printed as the rest of the game: dots that grow to the foot, a light
      // falling across, a lit top edge and a thick side below.
      '<path d="$_dots" fill="$ink" fill-opacity="0.24"/>'
      '<path d="M52 0H84L38 140H6Z M94 0H101L55 140H48Z" fill="$edge" '
      'fill-opacity="0.17"/>'
      '<path d="M0 90H120V114H0Z" fill="$ink"/>'
      '<path d="M0 91H120V93H0Z" fill="$edge" fill-opacity="0.28"/>'
      '<path d="M0 114H120V117H0Z" fill="$ink" fill-opacity="0.35"/>'
      '<path d="M-20 -20H140V170H-20Z$shape" fill-rule="evenodd" '
      'fill="$ink" fill-opacity="0.42" transform="translate(0 -8)"/>'
      '<path d="M-20 -20H140V170H-20Z$shape" fill-rule="evenodd" '
      'fill="$edge" fill-opacity="0.6" transform="translate(0 5)"/>'
      '</g>'
      '<path d="$shape" fill="none" stroke="$ink" stroke-width="4" '
      'stroke-linejoin="round"/>'
      '<circle cx="60" cy="$medallionY" r="19" fill="$ink" '
      'stroke="$paper" stroke-width="2"/>'
      '<circle cx="60" cy="$medallionY" r="15.5" fill="none" stroke="$paper" '
      'stroke-opacity="0.22" stroke-width="1"/>'
      '<g transform="translate(${60 - center.dx} ${medallionY - center.dy})">'
      '<path d="$icon" fill="$paper" fill-rule="evenodd"/></g>'
      '</svg>';
}

/// The dots of ink of a crest, bigger to the foot and to the right.
final _dots = () {
  final path = StringBuffer();
  const step = 8.0;
  var row = 0;
  for (var y = 138.0; y > 0; y -= step * .87, row++) {
    for (var x = row.isOdd ? step / 2 : 0.0; x < 124; x += step) {
      final r = 3.6 * (.62 * x / 120 + .5 - (138 - y) / 138);
      if (r < .5) continue;
      final d = r.toStringAsFixed(1), w = (2 * r).toStringAsFixed(1);
      path.write(
        'M${(x - r).toStringAsFixed(1)} ${y.toStringAsFixed(1)}'
        'a$d $d 0 1 0 $w 0a$d $d 0 1 0 -$w 0Z',
      );
    }
  }
  return path.toString();
}();

String _shapePath(CrestShape shape) => switch (shape) {
  CrestShape.shield =>
    'M10 8H110V70C110 104 86 124 60 134C34 124 10 104 10 70V8Z',
  CrestShape.classic =>
    'M10 20C43.3 6.7 76.7 6.7 110 20V76C110 108 84 126 60 136'
        'C36 126 10 108 10 76V20Z',
  CrestShape.round =>
    'M60 14C90.9 14 116 39.1 116 70C116 100.9 90.9 126 60 126'
        'C29.1 126 4 100.9 4 70C4 39.1 29.1 14 60 14Z',
  CrestShape.diamond => 'M60 6L114 70L60 134L6 70Z',
  CrestShape.banner => 'M12 8H108V132L60 112L12 132Z',
};

/// The icon path and the point of it that sits in the middle of the medallion.
(Offset, String) _icon(CrestIcon icon) => switch (icon) {
  CrestIcon.star => (
    const Offset(118, 222),
    'M118 212L120.9 218.6L128 219.2L122.6 223.9L124.2 231L118 227.3'
        'L111.8 231L113.4 223.9L108 219.2L115.1 218.6L118 212Z',
  ),
  CrestIcon.castle => (
    const Offset(290, 222),
    'M282 232V219H284V215H286.5V219H288.5V215H291.5V219H293.5V215H296'
        'V219H298V232H292V227H288V232H282Z',
  ),
  CrestIcon.crown => (
    const Offset(462, 222),
    'M453 228H471V231H453V228ZM453 216L457.5 221L462 213L466.5 221'
        'L471 216L469.4 226.5H454.6L453 216Z',
  ),
  CrestIcon.ball => (
    const Offset(634, 222),
    'M634 212C636.652 212 639.196 213.054 641.071 214.929'
        'C642.946 216.804 644 219.348 644 222'
        'C644 224.652 642.946 227.196 641.071 229.071'
        'C639.196 230.946 636.652 232 634 232'
        'C631.348 232 628.804 230.946 626.929 229.071'
        'C625.054 227.196 624 224.652 624 222'
        'C624 219.348 625.054 216.804 626.929 214.929'
        'C628.804 213.054 631.348 212 634 212ZM634 217.5L638.3 220.6'
        'L636.7 225.6H631.3L629.7 220.6L634 217.5Z',
  ),
  CrestIcon.sun => (
    const Offset(806, 228),
    'M806 222.5C807.459 222.5 808.858 223.079 809.889 224.111'
        'C810.921 225.142 811.5 226.541 811.5 228'
        'C811.5 229.459 810.921 230.858 809.889 231.889'
        'C808.858 232.921 807.459 233.5 806 233.5'
        'C804.541 233.5 803.142 232.921 802.111 231.889'
        'C801.079 230.858 800.5 229.459 800.5 228'
        'C800.5 226.541 801.079 225.142 802.111 224.111'
        'C803.142 223.079 804.541 222.5 806 222.5ZM805 216H807V220.5H805'
        'V216ZM805 235.5H807V240H805V235.5ZM794 227H798.5V229H794V227Z'
        'M813.5 227H818V229H813.5V227ZM797.3 220.7L798.7 219.3L801.9 222.5'
        'L800.5 223.9L797.3 220.7ZM810.1 233.5L811.5 232.1L814.7 235.3'
        'L813.3 236.7L810.1 233.5ZM797.3 235.3L800.5 232.1L801.9 233.5'
        'L798.7 236.7L797.3 235.3ZM810.1 222.5L813.3 219.3L814.7 220.7'
        'L811.5 223.9L810.1 222.5Z',
  ),
  CrestIcon.waves => (
    const Offset(118, 438),
    'M108 435C111 435 111 432 114 432C117 432 117 435 120 435'
        'C123 435 123 432 126 432C129 432 128 432.5 128 432.5V436.5'
        'C128 436.5 127 436 126 436C123 436 123 439 120 439'
        'C117 439 117 436 114 436C111 436 111 439 108 439V435ZM108 443'
        'C111 443 111 440 114 440C117 440 117 443 120 443'
        'C123 443 123 440 126 440C129 440 128 440.5 128 440.5V444.5'
        'C128 444.5 127 444 126 444C123 444 123 447 120 447'
        'C117 447 117 444 114 444C111 444 111 447 108 447V443Z',
  ),
  CrestIcon.chevrons => (
    const Offset(290, 438),
    'M281 430L289 438L281 446H286L294 438L286 430H281ZM289 430L297 438'
        'L289 446H292L300 438L292 430H289Z',
  ),
  CrestIcon.bolt => (
    const Offset(634, 438),
    'M635 428L626 440H632L631 448L640 436H634L635 428Z',
  ),
};
