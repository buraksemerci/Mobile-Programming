import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_button.dart';
import '../../core/models/club.dart';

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

  @override
  Widget build(BuildContext context) => Scaffold(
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
                    Text(
                      'YOUR CLUB',
                      style: FbdText.titleL.copyWith(color: FbdColors.ink),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(height: 168, child: ClubCrest(_club)),
                    const SizedBox(height: 24),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 10,
                      children: [
                        Expanded(
                          child: _field(
                            _name,
                            'Name',
                            maxLength: Club.maxNameLength,
                            onChanged: _onName,
                          ),
                        ),
                        SizedBox(
                          width: 96,
                          child: _field(
                            _code,
                            'Code',
                            maxLength: Club.maxCodeLength,
                            isCode: true,
                            onChanged: (code) =>
                                setState(() => _isCodeOwn = code.isNotEmpty),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    GridView.count(
                      crossAxisCount: 3,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        for (final crest in starterCrests) _option(crest),
                      ],
                    ),
                  ],
                ),
              ),
              FbdButton(
                'Save club',
                onPressed: _isValid ? () => widget.onSaved(_club) : null,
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
    OutlineInputBorder border(double width) => OutlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide(color: FbdColors.ink, width: width),
    );
    return TextField(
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
      style: FbdText.bodyM.copyWith(color: FbdColors.ink),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: FbdText.bodyM.copyWith(color: FbdColors.textSecondary),
        filled: true,
        fillColor: FbdColors.raised,
        enabledBorder: border(2),
        focusedBorder: border(3),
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
          HapticFeedback.selectionClick();
          setState(() => _crest = crest);
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isSelected ? FbdColors.sunken : FbdColors.raised,
            border: Border.all(
              color: isSelected ? FbdColors.accent : FbdColors.ink,
              width: isSelected ? 4 : 2,
            ),
          ),
          child: ClubCrest(
            Club(name: _cleanName, code: _code.text, crest: crest),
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
