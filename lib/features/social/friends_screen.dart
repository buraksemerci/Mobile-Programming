import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/haptics.dart';
import '../../app/stage.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/paper_scaffold.dart';
import '../../app/widgets/score_board.dart';
import '../../app/widgets/slab.dart';
import '../../core/models/friend.dart';
import '../../services/lobby.dart';
import 'friend_list.dart';
import 'friends_model.dart';

/// My code to pass on, a place for the code of a friend, and the friends.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key, required this.friends});

  final FriendsModel friends;

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final _stage = GlobalKey<StageState>();
  final _input = TextEditingController();
  JoinError? _error;
  bool _isBusy = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (_input.text.length != FriendsState.codeLength || _isBusy) return;
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await widget.friends.add(_input.text);
      Haptics.heavy();
      _input.clear();
      FocusManager.instance.primaryFocus?.unfocus();
    } on LobbyException catch (exception) {
      _error = exception.error;
    }
    if (mounted) setState(() => _isBusy = false);
  }

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    return PaperScaffold(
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
                StageSlide(
                  from: AxisDirection.up,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Transform.translate(
                      offset: const Offset(-12, 0),
                      child: FbdIconButton(
                        'close',
                        label: text.close,
                        onPressed: () => _stage.currentState!.close<void>(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                StageSlide(from: AxisDirection.left, child: _myCode(text)),
                const SizedBox(height: 14),
                StageSlide(
                  from: AxisDirection.right,
                  delay: .05,
                  child: _field(text),
                ),
                if (_error case final error?)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      error == JoinError.offline
                          ? text.errorOffline
                          : text.errorNoFriend,
                      style: FbdText.bodyM.copyWith(color: FbdColors.accent),
                    ),
                  ),
                const SizedBox(height: 20),
                Expanded(
                  child: StageSlide(
                    from: AxisDirection.right,
                    delay: .1,
                    child: FriendList(friends: widget.friends, canRemove: true),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Two players stick out of a blue bar with my code. A tap copies it.
  Widget _myCode(AppText text) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () {
      final code = widget.friends.code;
      if (code == null) return;
      Haptics.select();
      Clipboard.setData(ClipboardData(text: code));
    },
    child: SizedBox(
      height: 96,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned(
            left: 26,
            right: 0,
            top: 14,
            bottom: 8,
            child: InkBar(color: FbdColors.glowMine),
          ),
          const Positioned(
            left: 2,
            top: 2,
            child: Halo(
              color: FbdColors.glowMine,
              child: FbdIcon('friends', size: 88, color: FbdColors.paper),
            ),
          ),
          Positioned(
            left: 108,
            right: 12,
            top: 14,
            bottom: 8,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 4,
              children: [
                Text(
                  text.myCode,
                  style: FbdText.labelM.copyWith(color: FbdColors.paper),
                ),
                Flexible(
                  child: FittedBox(
                    child: ListenableBuilder(
                      listenable: widget.friends,
                      builder: (context, _) => Text(
                        widget.friends.code ?? '······',
                        style: FbdText.titleL.copyWith(
                          letterSpacing: 5,
                          color: FbdColors.paper,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _field(AppText text) => SizedBox(
    height: 60,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Expanded(
          child: CustomPaint(
            painter: const SlabPainter(FbdColors.ink, lip: 0),
            child: Center(
              child: TextField(
                controller: _input,
                autocorrect: false,
                enableSuggestions: false,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[A-Za-z]')),
                  LengthLimitingTextInputFormatter(FriendsState.codeLength),
                  TextInputFormatter.withFunction(
                    (_, value) =>
                        value.copyWith(text: value.text.toUpperCase()),
                  ),
                ],
                onChanged: (_) => setState(() => _error = null),
                onSubmitted: (_) => _add(),
                style: FbdText.titleM.copyWith(
                  letterSpacing: 5,
                  color: FbdColors.paper,
                ),
                cursorColor: FbdColors.accent,
                decoration: InputDecoration(
                  hintText: text.friendCode6,
                  hintStyle: FbdText.bodyM.copyWith(
                    color: FbdColors.disabledText,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 66,
          child: Semantics(
            container: true,
            button: true,
            label: text.addFriend,
            excludeSemantics: true,
            child: Pressable(
              onTap: _add,
              builder: (context, isDown) => Slab(
                color: FbdColors.accent,
                isDown: isDown,
                child: Center(
                  child: _isBusy
                      ? const PlainNumber('…', size: 24)
                      : const FbdIcon(
                          'friend_add',
                          size: 34,
                          color: FbdColors.paper,
                        ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
