import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../core/models/club.dart';
import '../../services/lobby.dart';
import '../../services/room_link.dart';

/// Play a friend: my room code to pass on, or theirs to type in.
class LobbyScreen extends StatefulWidget {
  const LobbyScreen({
    super.key,
    required this.lobby,
    required this.club,
    required this.onMatch,
  });

  final Lobby lobby;
  final Club club;
  final ValueChanged<RoomLink> onMatch;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  static const _codeLength = 4;

  final _code = TextEditingController();
  OpenRoom? _room;
  JoinError? _openError;
  JoinError? _joinError;
  bool _isJoining = false;
  bool _isDone = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _room?.close();
    _code.dispose();
    super.dispose();
  }

  void _start(RoomLink link) {
    if (_isDone || !mounted) {
      link.close();
      return;
    }
    _isDone = true;
    HapticFeedback.heavyImpact();
    widget.onMatch(link);
  }

  Future<void> _open() async {
    setState(() => _openError = null);
    try {
      final room = await widget.lobby.open(widget.club);
      if (!mounted) {
        await room.close();
        return;
      }
      setState(() => _room = room);
      unawaited(room.joined.then(_start));
    } on LobbyException catch (exception) {
      if (mounted) setState(() => _openError = exception.error);
    }
  }

  Future<void> _join(String code) async {
    setState(() {
      _joinError = null;
      _isJoining = code.length == _codeLength;
    });
    if (!_isJoining) return;
    try {
      _start(await widget.lobby.join(code, widget.club));
    } on LobbyException catch (exception) {
      if (!mounted) return;
      setState(() {
        _joinError = exception.error;
        _isJoining = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      minimum: const EdgeInsets.only(bottom: 16),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Transform.translate(
                offset: const Offset(-12, 0),
                child: FbdIconButton(
                  'close',
                  label: 'Close',
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
            const SizedBox(height: 24),
            _mine(),
            const SizedBox(height: 40),
            _theirs(),
          ],
        ),
      ),
    ),
  );

  Widget _mine() => Container(
    color: FbdColors.accent,
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
    child: Column(
      spacing: 12,
      children: [
        Text(
          'YOUR CODE',
          style: FbdText.labelM.copyWith(color: FbdColors.paper),
        ),
        SizedBox(
          height: 100,
          child: Center(
            child: switch ((_room, _openError)) {
              (final room?, _) => FittedBox(
                child: Text(
                  room.code,
                  semanticsLabel: room.code.split('').join(' '),
                  style: FbdText.timer.copyWith(
                    letterSpacing: 8,
                    color: FbdColors.paper,
                  ),
                ),
              ),
              (_, final error?) => FbdButton(
                '${error.message} · retry',
                style: FbdButtonStyle.tertiary,
                onPressed: _open,
              ),
              _ => const CircularProgressIndicator(color: FbdColors.paper),
            },
          ),
        ),
      ],
    ),
  );

  Widget _theirs() {
    OutlineInputBorder border(double width) => OutlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide(color: FbdColors.ink, width: width),
    );
    return TextField(
      controller: _code,
      enabled: !_isJoining,
      onChanged: _join,
      autocorrect: false,
      enableSuggestions: false,
      textAlign: TextAlign.center,
      textCapitalization: TextCapitalization.characters,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp('[A-Za-z]')),
        LengthLimitingTextInputFormatter(_codeLength),
        TextInputFormatter.withFunction(
          (_, value) => value.copyWith(text: value.text.toUpperCase()),
        ),
      ],
      style: FbdText.rating.copyWith(letterSpacing: 8, color: FbdColors.ink),
      decoration: InputDecoration(
        labelText: "Friend's code",
        labelStyle: FbdText.bodyM.copyWith(color: FbdColors.textSecondary),
        errorText: _joinError?.message,
        filled: true,
        fillColor: FbdColors.raised,
        enabledBorder: border(2),
        disabledBorder: border(2),
        focusedBorder: border(3),
        errorBorder: border(2),
        focusedErrorBorder: border(3),
      ),
    );
  }
}
