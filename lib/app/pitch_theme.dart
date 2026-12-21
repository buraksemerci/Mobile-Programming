import 'dart:ui';

/// The grass a player sees his matches on. Each phone shows its own; the
/// rival's only meets it for a moment at kick-off.
enum PitchTheme {
  pine(Color(0xFF1F5540), Color(0xFF25614A)),
  night(Color(0xFF17463A), Color(0xFF1D5244)),
  olive(Color(0xFF3A5A34), Color(0xFF43653C)),
  board(Color(0xFF1D3A52), Color(0xFF244560)),
  clay(Color(0xFF6A5334), Color(0xFF745C3B));

  const PitchTheme(this.dark, this.light);

  /// The two stripes of the grass.
  final Color dark;
  final Color light;

  static PitchTheme byIndex(int? index) =>
      values[(index ?? 0).clamp(0, values.length - 1)];

  /// A theme for the rival that does not look like mine.
  PitchTheme get other => this == board ? pine : board;
}
