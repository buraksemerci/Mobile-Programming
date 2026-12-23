import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/haptics.dart';
import '../../app/text.dart';
import '../../app/stage.dart';
import '../../app/theme.dart';
import '../../app/widgets/slab.dart';
import '../../app/widgets/choice.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/paper_scaffold.dart';
import '../../core/models/club.dart';
import '../../services/lobby.dart';
import '../../app/widgets/pages.dart';
import '../../services/room_link.dart';
import '../social/friend_list.dart';
import '../social/friends_model.dart';

enum _Step { choose, create, join }

/// Play a friend: one player opens a game and passes on its code, the other
/// one joins with it.
class LobbyScreen extends StatefulWidget {
  const LobbyScreen({
    super.key,
    required this.lobby,
    required this.club,
    required this.onMatch,
    this.friends,
    this.onFriends,
  });

  /// Who can be asked without a code.
  final FriendsModel? friends;

  /// Opens the friends to add one.
  final VoidCallback? onFriends;

  final Lobby lobby;
  final Club club;
  final ValueChanged<RoomLink> onMatch;

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  final _stage = GlobalKey<StageState>();

  /// The stage of the step on screen: a new one for each step, so its parts
  /// come in.
  var _stepStage = GlobalKey<StageState>();

  /// The step's parts go to their edges, then the new step's come in.
  Future<void> _switch(_Step step, [VoidCallback? also]) async {
    if (step == _step) return;
    await _stepStage.currentState?.leave();
    if (!mounted) return;
    setState(() {
      _step = step;
      _stepStage = GlobalKey<StageState>();
      also?.call();
    });
  }

  /// The whole screen goes to its edges.
  Future<void> _leave() => Future.wait([
    ?_stage.currentState?.leave(),
    ?_stepStage.currentState?.leave(),
  ]);

  static const _codeLength = 4;

  final _code = TextEditingController();
  _Step _step = _Step.choose;
  bool _isFinal = false;
  OpenRoom? _room;
  JoinError? _error;
  bool _isBusy = false;
  bool _isDone = false;

  @override
  void dispose() {
    _room?.close();
    _code.dispose();
    super.dispose();
  }

  Future<void> _back() async {
    if (_step == _Step.choose) {
      await _leave();
      if (mounted) Navigator.pop(context);
      return;
    }
    _room?.close();
    _room = null;
    await _switch(_Step.choose, () {
      _error = null;
      _isBusy = false;
      _code.clear();
    });
  }

  void _start(RoomLink link) {
    if (_isDone || !mounted) {
      link.close();
      return;
    }
    _isDone = true;
    Haptics.heavy();
    // The lobby clears before the match comes in.
    unawaited(
      _leave().then((_) {
        if (mounted) widget.onMatch(link);
      }),
    );
  }

  Future<void> _create() async {
    if (_step == _Step.create) {
      setState(() => _error = null);
    } else {
      await _switch(_Step.create, () => _error = null);
    }
    if (!mounted) return;
    try {
      final room = await widget.lobby.open(widget.club, isFinal: _isFinal);
      if (!mounted || _step != _Step.create) {
        await room.close();
        return;
      }
      setState(() => _room = room);
      unawaited(room.joined.then(_start, onError: _onMismatch));
    } on LobbyException catch (exception) {
      if (mounted) setState(() => _error = exception.error);
    }
  }

  void _onMismatch(Object error) {
    if (!mounted || error is! LobbyException) return;
    setState(() {
      _room = null;
      _error = error.error;
    });
  }

  Future<void> _join(String code) async {
    setState(() {
      _error = null;
      _isBusy = code.length == _codeLength;
    });
    if (!_isBusy) return;
    try {
      _start(await widget.lobby.join(code, widget.club));
    } on LobbyException catch (exception) {
      if (!mounted) return;
      setState(() {
        _error = exception.error;
        _isBusy = false;
      });
    }
  }

  String _message(JoinError error) => switch (error) {
    JoinError.noRoom => context.text.errorNoRoom,
    JoinError.full => context.text.errorFull,
    JoinError.version => context.text.errorVersion,
    JoinError.offline => context.text.errorOffline,
  };

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == _Step.choose,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    child: PaperScaffold(
      stageKey: _stage,
      body: SafeArea(
        minimum: const EdgeInsets.only(bottom: 16),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.2,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              StageSlide(
                from: AxisDirection.up,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Transform.translate(
                    offset: const Offset(-12, 0),
                    child: FbdIconButton(
                      'close',
                      label: context.text.close,
                      onPressed: _back,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Stage(
                key: _stepStage,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...switch (_step) {
                      _Step.choose => [
                        for (final (i, part) in _choices().indexed)
                          StageSlide(
                            from: i.isEven
                                ? AxisDirection.left
                                : AxisDirection.right,
                            delay: i * .04,
                            child: part,
                          ),
                      ],
                      _Step.create => [
                        StageSlide(from: AxisDirection.right, child: _ticket()),
                      ],
                      _Step.join => [
                        StageSlide(
                          from: AxisDirection.left,
                          child: _codeField(),
                        ),
                      ],
                    },
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  List<Widget> _choices() => [
    SizedBox(
      height: 64,
      child: Row(
        spacing: 8,
        children: [
          for (final isFinal in [false, true])
            Expanded(
              child: Choice(
                isFinal ? context.text.finalMatch : context.text.normalMatch,
                isSelected: _isFinal == isFinal,
                onTap: () {
                  Haptics.select();
                  setState(() => _isFinal = isFinal);
                },
              ),
            ),
        ],
      ),
    ),
    const SizedBox(height: 12),
    FbdButton(
      context.text.create,
      icon: const FbdIcon('play', size: 40, color: FbdColors.paper),
      onPressed: _create,
    ),
    const SizedBox(height: 12),
    FbdButton(
      context.text.join,
      style: FbdButtonStyle.secondary,
      onPressed: () => _switch(_Step.join),
    ),
    if (widget.friends case final friends?) ...[
      const SizedBox(height: 28),
      Row(
        children: [
          Expanded(
            child: Text(
              nameUpperCase(context.text.friends),
              style: FbdText.titleM.copyWith(color: FbdColors.ink),
            ),
          ),
          if (widget.onFriends case final onFriends?)
            IconButton(
              tooltip: context.text.addFriend,
              onPressed: onFriends,
              icon: const FbdIcon('friend_add', size: 30),
            ),
        ],
      ),
      const SizedBox(height: 4),
      SizedBox(
        height: 3 * FriendList.row + 2 * FriendList.gap + FbdPages.dots,
        child: FriendList(friends: friends, isFinal: _isFinal),
      ),
    ],
  ];

  Widget _ticket() => Slab(
    color: _isFinal ? FbdColors.ink : FbdColors.accent,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        spacing: 12,
        children: [
          if (_isFinal)
            Text(
              context.text.finalMatch,
              style: FbdText.titleL.copyWith(color: FbdColors.tierGold),
            ),
          Text(
            context.text.yourCode,
            style: FbdText.labelM.copyWith(color: FbdColors.paper),
          ),
          SizedBox(
            height: 100,
            child: Center(
              child: switch ((_room, _error)) {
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
                (_, final error?) => Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    Text(
                      _message(error),
                      style: FbdText.bodyS.copyWith(color: FbdColors.paper),
                    ),
                    FbdButton(
                      context.text.retry,
                      style: FbdButtonStyle.tertiary,
                      onPressed: _create,
                    ),
                  ],
                ),
                _ => const CircularProgressIndicator(color: FbdColors.paper),
              },
            ),
          ),
        ],
      ),
    ),
  );

  Widget _codeField() {
    // One colour: the frame is the field's own ink.
    OutlineInputBorder border(double width) => const OutlineInputBorder(
      borderRadius: BorderRadius.zero,
      borderSide: BorderSide.none,
    );
    final error = _error;
    return CustomPaint(
      // The words of an error stand under the field, not on it.
      painter: error == null ? const SlabPainter(FbdColors.ink, lip: 0) : null,
      child: TextField(
        controller: _code,
        enabled: !_isBusy,
        autofocus: true,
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
        style: FbdText.rating.copyWith(
          letterSpacing: 8,
          color: FbdColors.paper,
        ),
        cursorColor: FbdColors.accent,
        decoration: InputDecoration(
          labelText: context.text.friendCode,
          labelStyle: FbdText.bodyM.copyWith(color: FbdColors.disabledText),
          floatingLabelStyle: FbdText.labelM.copyWith(color: FbdColors.paper),
          errorText: error == null ? null : _message(error),
          filled: true,
          fillColor: error == null ? Colors.transparent : FbdColors.ink,
          enabledBorder: border(2),
          disabledBorder: border(2),
          focusedBorder: border(3),
          errorBorder: border(2),
          focusedErrorBorder: border(3),
        ),
      ),
    );
  }
}
