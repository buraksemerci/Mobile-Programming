import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/text.dart';
import '../../app/haptics.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../app/widgets/slab.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/paper_scaffold.dart';
import '../../core/models/club.dart';
import 'crest_screen.dart';

/// S1 · found a club, or change it later: a name, a short code and one of the
/// ready-made crests.
class ClubScreen extends StatefulWidget {
  const ClubScreen({super.key, this.club, required this.onSaved});

  /// The club to change; null when founding one.
  final Club? club;
  final ValueChanged<Club> onSaved;

  @override
  State<ClubScreen> createState() => _ClubScreenState();
}

class _ClubScreenState extends State<ClubScreen> {
  late final _name = TextEditingController(text: widget.club?.name);
  late final _code = TextEditingController(text: widget.club?.code);
  late CrestDesign _crest = widget.club?.crest ?? starterCrests.first;

  /// Until the player types a code, it follows the name.
  late bool _isCodeOwn = widget.club != null;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    super.dispose();
  }

  String get _cleanName => _name.text.trim();

  bool get _isValid =>
      _cleanName.length >= Club.minNameLength &&
      _code.text.length >= Club.minCodeLength;

  Club get _club => Club(name: _cleanName, code: _code.text, crest: _crest);

  void _onName(String _) => setState(() {
    if (!_isCodeOwn) _code.text = suggestCode(_cleanName);
  });

  final _stage = GlobalKey<StageState>();

  /// Opens the crest editor; its crest is kept only if it closes with one.
  Future<void> _design() async {
    FocusScope.of(context).unfocus();
    final crest = await _stage.currentState?.open(
      StageRoute<CrestDesign>((context) => CrestScreen(club: _club)),
    );
    if (crest != null && mounted) setState(() => _crest = crest);
  }

  /// The screen clears before it closes.
  Future<void> _save() async {
    final club = _club;
    await _stage.currentState?.leave();
    if (mounted) widget.onSaved(club);
  }

  @override
  Widget build(BuildContext context) => PaperScaffold(
    stageKey: _stage,
    body: SafeArea(
      minimum: const EdgeInsets.only(bottom: 16),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  children: [
                    StageSlide(
                      from: AxisDirection.up,
                      child: InkTitle(context.text.yourClub),
                    ),
                    const SizedBox(height: 20),
                    StageSlide(
                      from: AxisDirection.up,
                      delay: .05,
                      child: Center(
                        child: Halo(
                          color: FbdColors.ink,
                          width: 7,
                          edge: 3,
                          child: SizedBox(
                            height: 168,
                            width: 168 * ClubCrest.aspectRatio,
                            child: ClubCrest(_club, hasEdge: true),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    StageSlide(
                      from: AxisDirection.left,
                      delay: .1,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 10,
                        children: [
                          Expanded(
                            child: _field(
                              _name,
                              context.text.clubName,
                              maxLength: Club.maxNameLength,
                              onChanged: _onName,
                            ),
                          ),
                          SizedBox(
                            width: 96,
                            child: _field(
                              _code,
                              context.text.clubCode,
                              maxLength: Club.maxCodeLength,
                              isCode: true,
                              onChanged: (code) =>
                                  setState(() => _isCodeOwn = code.isNotEmpty),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    StageSlide(
                      from: AxisDirection.right,
                      delay: .15,
                      child: GridView.count(
                        crossAxisCount: 3,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        children: [
                          for (final crest in starterCrests) _option(crest),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    StageSlide(
                      from: AxisDirection.left,
                      delay: .18,
                      child: FbdButton(
                        context.text.designCrest,
                        style: FbdButtonStyle.secondary,
                        icon: const FbdIcon(
                          'club',
                          size: 40,
                          color: FbdColors.paper,
                        ),
                        onPressed: _design,
                      ),
                    ),
                  ],
                ),
              ),
              StageSlide(
                from: AxisDirection.down,
                delay: .2,
                child: FbdButton(
                  context.text.saveClub,
                  onPressed: _isValid ? _save : null,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    required int maxLength,
    required ValueChanged<String> onChanged,
    bool isCode = false,
  }) {
    // One colour: an ink field without a frame, so the label stays inside.
    const border = UnderlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide.none,
    );
    return CustomPaint(
      painter: const SlabPainter(FbdColors.ink, lip: 0),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        autocorrect: false,
        enableSuggestions: false,
        textCapitalization: isCode
            ? TextCapitalization.characters
            : TextCapitalization.words,
        textInputAction: TextInputAction.done,
        inputFormatters: [
          LengthLimitingTextInputFormatter(maxLength),
          if (isCode) const _CodeFormatter(),
        ],
        style: FbdText.titleM.copyWith(fontSize: 20, color: FbdColors.paper),
        cursorColor: FbdColors.accent,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: FbdText.bodyM.copyWith(color: FbdColors.disabledText),
          floatingLabelStyle: FbdText.labelM.copyWith(color: FbdColors.paper),
          counterStyle: FbdText.labelS.copyWith(color: FbdColors.textSecondary),
          filled: true,
          fillColor: Colors.transparent,
          enabledBorder: border,
          focusedBorder: border,
        ),
      ),
    );
  }

  Widget _option(CrestDesign crest) {
    final isSelected = crest == _crest;
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Crest, ${crest.shape.name}, ${crest.icon.name}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () {
          Haptics.select();
          setState(() => _crest = crest);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(12),
          // The chosen one is an ink tile; the others plain paper.
          color: isSelected ? FbdColors.ink : FbdColors.sunken,
          child: ClubCrest(
            Club(name: _cleanName, code: _code.text, crest: crest),
            hasEdge: isSelected,
          ),
        ),
      ),
    );
  }
}

/// KBS for "Kuzey Boğaz SK": the first letters of the words, or the first
/// three letters of a single word.
String suggestCode(String name) {
  final words = [
    for (final word in nameUpperCase(name).split(RegExp(r'\s+')))
      if (word.isNotEmpty) word,
  ];
  final code = words.length > 1
      ? words.map((word) => word[0]).join()
      : words.join();
  final length = words.length > 1 ? Club.maxCodeLength : 3;
  return code.length > length ? code.substring(0, length) : code;
}

/// Capital letters only, with the Turkish i.
class _CodeFormatter extends TextInputFormatter {
  const _CodeFormatter();

  static final _other = RegExp(r'[^\p{L}]', unicode: true);

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = nameUpperCase(newValue.text.replaceAll(_other, ''));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
