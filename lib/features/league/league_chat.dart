import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';

import '../../app/haptics.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/club_crest.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/score_board.dart';
import '../../app/widgets/slab.dart';
import '../../core/models/league.dart';
import '../../core/models/league_cup.dart';
import 'league_model.dart';

/// What happens in the league, the newest at the bottom: what the members
/// say, the matches they played and the ones they wait for.
class LeagueChat extends StatefulWidget {
  const LeagueChat({
    super.key,
    required this.league,
    required this.model,
    required this.isTyping,
    required this.onMatch,
    required this.onCup,
    this.opening,
  });

  static const quick = {
    '👏': 'clap',
    '🔥': 'fire',
    '😂': 'laugh',
    '😱': 'shock',
  };

  final League league;
  final LeagueModel model;

  /// The keyboard is open and takes the place of the quick answers.
  final bool isTyping;

  /// Opens a match, or a cup.
  final ValueChanged<LeagueResult> onMatch;
  final ValueChanged<CupNews> onCup;

  /// The match that is about to open.
  final String? opening;

  @override
  State<LeagueChat> createState() => _LeagueChatState();
}

class _LeagueChatState extends State<LeagueChat> {
  final _input = TextEditingController();

  @override
  void initState() {
    super.initState();
    _see();
  }

  @override
  void didUpdateWidget(LeagueChat oldWidget) {
    super.didUpdateWidget(oldWidget);
    _see();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _see() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) widget.model.see();
  });

  static void _hideKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

  Future<void> _send() async {
    final words = _input.text;
    if (words.trim().isEmpty) return;
    Haptics.select();
    _input.clear();
    // It comes back when it did not go out.
    if (!await widget.model.say(words) && mounted && _input.text.isEmpty) {
      _input.text = words;
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = widget.league.feed;
    return Column(
      children: [
        Expanded(
          // A touch beside the field, or a pull, puts the keyboard away.
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _hideKeyboard,
            child: ListView.builder(
              reverse: true,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              itemCount: feed.length,
              itemBuilder: (context, i) {
                final at = feed.length - 1 - i;
                return switch (feed[at]) {
                  final LeagueMessage message => _message(
                    message,
                    isFirst: switch (at == 0 ? null : feed[at - 1]) {
                      LeagueMessage(:final uid) => uid != message.uid,
                      _ => true,
                    },
                  ),
                  final LeagueResult result => _result(result),
                  final LeagueCall call => _call(context.text, call),
                  final CupNews news => _cup(context.text, news),
                  _ => const SizedBox(),
                };
              },
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (!widget.isTyping) ...[
          Row(
            spacing: 8,
            children: [
              Expanded(flex: 3, child: _callButton(context.text)),
              for (final emoji in LeagueChat.quick.keys)
                Expanded(
                  child: Pressable(
                    onTap: () {
                      Haptics.select();
                      unawaited(widget.model.say(emoji));
                    },
                    builder: (context, isDown) => Slab(
                      color: FbdColors.raised,
                      isDown: isDown,
                      lip: 5,
                      child: SizedBox(
                        height: 38,
                        child: Center(child: _emoji(emoji, 28)),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        _field(context.text),
      ],
    );
  }

  Widget _field(AppText text) => SizedBox(
    height: 52,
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
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                onEditingComplete: () {}, // The keyboard stays for the next.
                inputFormatters: [
                  LengthLimitingTextInputFormatter(LeagueMessage.maxLength),
                ],
                style: FbdText.bodyM.copyWith(color: FbdColors.paper),
                cursorColor: FbdColors.accent,
                decoration: InputDecoration(
                  hintText: text.message,
                  hintStyle: FbdText.bodyM.copyWith(
                    color: FbdColors.disabledText,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                ),
              ),
            ),
          ),
        ),
        SizedBox(
          width: 56,
          child: Semantics(
            button: true,
            label: text.send,
            excludeSemantics: true,
            child: Pressable(
              onTap: _send,
              builder: (context, isDown) => Slab(
                color: FbdColors.accent,
                isDown: isDown,
                child: const Center(
                  child: FbdIcon('send', size: 24, color: FbdColors.paper),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  /// Puts an open match in the chat, or takes it back.
  /// In a cup it is the next match of the cup instead.
  Widget _callButton(AppText text) {
    final model = widget.model, tie = model.tie;
    final rival = tie?.rivalOf(widget.league.me);
    final isCalling = model.caller.calling == (rival ?? LeagueModel.everybody);
    final isWaiting = model.isInCup && rival == null;
    return Semantics(
      button: true,
      child: Pressable(
        onTap: isWaiting || model.caller.isJoining
            ? null
            : () {
                Haptics.medium();
                tie == null ? model.toggleCall() : model.playTie(tie);
              },
        builder: (context, isDown) => Slab(
          color: isWaiting
              ? FbdColors.disabledFill
              : isCalling
              ? FbdColors.ink
              : FbdColors.accent,
          isDown: isDown,
          lip: 5,
          child: SizedBox(
            height: 38,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  spacing: 6,
                  children: [
                    FbdIcon(
                      model.isInCup ? 'league' : 'whistle',
                      size: 24,
                      color: isWaiting
                          ? FbdColors.disabledText
                          : FbdColors.paper,
                    ),
                    PlainNumber(
                      nameUpperCase(
                        isWaiting
                            ? text.leagueCup
                            : isCalling
                            ? text.callBack
                            : rival == null
                            ? text.callMatch
                            : '${text.play} · '
                                  '${widget.league.member(rival)?.club.code ?? ''}',
                      ),
                      size: 18,
                      color: isWaiting
                          ? FbdColors.disabledText
                          : FbdColors.paper,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _crest(String uid, double height) => SizedBox(
    height: height,
    width: height * ClubCrest.aspectRatio,
    child: switch (widget.league.member(uid)?.club) {
      final club? => ClubCrest(club, hasEdge: true),
      null => null,
    },
  );

  /// A match that was played, as a small board that opens it.
  Widget _result(LeagueResult result) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Center(
      child: _opens(
        () => widget.onMatch(result),
        SizedBox(
          width: 216,
          height: 58,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              const Positioned(
                left: 20,
                right: 20,
                top: 8,
                bottom: 8,
                child: InkBar(),
              ),
              for (final (uid, isLeft) in [
                (result.home, true),
                (result.away, false),
              ])
                Positioned(
                  left: isLeft ? 0 : null,
                  right: isLeft ? null : 0,
                  child: Halo(
                    color: FbdColors.ink,
                    width: 4,
                    edge: 0,
                    child: _crest(uid, 54),
                  ),
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  if (result.cup != null)
                    const FbdIcon(
                      'league',
                      size: 20,
                      color: FbdColors.tierGold,
                    ),
                  PlainNumber(
                    widget.opening == result.match
                        ? '…'
                        : '${result.homeGoals} – ${result.awayGoals}',
                    size: 26,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _opens(VoidCallback open, Widget child) => Semantics(
    button: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Haptics.select();
        _hideKeyboard();
        open();
      },
      child: child,
    ),
  );

  /// A cup: to join, to play in, or who has won it. It opens the cup.
  Widget _cup(AppText text, CupNews news) {
    final cup = news.cup, me = widget.league.me;
    final champion = switch (cup.winner) {
      null => null,
      final uid => widget.league.member(uid)?.club,
    };
    final canJoin =
        !cup.isStarted &&
        cup.winner == null &&
        !cup.isFull &&
        !cup.players.contains(me);
    return Padding(
      padding: const EdgeInsets.only(top: 14, right: 2),
      child: _opens(
        () => widget.onCup(news),
        SizedBox(
          height: 66,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const Positioned(
                left: 22,
                right: 0,
                top: 5,
                bottom: 5,
                child: InkBar(),
              ),
              Positioned(
                left: 0,
                top: 0,
                child: Halo(
                  color: FbdColors.ink,
                  width: 5,
                  child: const FbdIcon(
                    'league',
                    size: 64,
                    color: FbdColors.tierGold,
                  ),
                ),
              ),
              Positioned(
                left: 78,
                right: 12,
                top: 5,
                bottom: 5,
                child: Row(
                  spacing: 10,
                  children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 3,
                          children: [
                            PlainNumber(
                              champion == null
                                  ? cup.isStarted
                                        ? text.cupDrawn
                                        : text.cupNews
                                  : nameUpperCase(champion.name),
                              size: 18,
                            ),
                            Text(
                              cup.winner != null
                                  ? text.cupChampion
                                  : '${cup.players.length} / '
                                        '${LeagueCup.maxPlayers}',
                              style: FbdText.labelM.copyWith(
                                color: FbdColors.tierGold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (champion != null)
                      SizedBox(
                        height: 48,
                        width: 48 * ClubCrest.aspectRatio,
                        child: ClubCrest(champion, hasEdge: true),
                      ),
                    if (canJoin)
                      Pressable(
                        onTap: () {
                          Haptics.medium();
                          unawaited(widget.model.joinCup());
                        },
                        builder: (context, isDown) => Slab(
                          color: FbdColors.tierGold,
                          isDown: isDown,
                          lip: 5,
                          child: SizedBox(
                            height: 38,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Center(
                                child: PlainNumber(
                                  nameUpperCase(text.join),
                                  size: 19,
                                  color: FbdColors.ink,
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      PlainNumber('›', size: 24),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Somebody waits for a match: whoever comes first plays it.
  Widget _call(AppText text, LeagueCall call) {
    final league = widget.league, caller = widget.model.caller;
    final isMine = call.from == league.me;
    final canCome = !isMine && (call.to == null || call.to == league.me);
    final club = league.member(call.from)?.club;
    if (club == null) return const SizedBox();
    return Padding(
      padding: const EdgeInsets.only(top: 14, right: 2),
      child: SizedBox(
        height: 66,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            const Positioned(
              left: 22,
              right: 0,
              top: 5,
              bottom: 5,
              child: CustomPaint(
                painter: SlabPainter(FbdColors.accent, lip: 5),
              ),
            ),
            Positioned(
              left: 4,
              top: 0,
              child: Halo(
                color: FbdColors.accent,
                width: 4,
                child: _crest(call.from, 62),
              ),
            ),
            Positioned(
              left: 72,
              right: 10,
              top: 5,
              bottom: 10,
              child: Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 3,
                        children: [
                          PlainNumber(nameUpperCase(club.name), size: 18),
                          Text(
                            call.to == null
                                ? text.looksForMatch
                                : '${text.cupMatch} · '
                                      '${league.member(call.to!)?.club.code ?? ''}',
                            style: FbdText.labelM.copyWith(
                              color: FbdColors.paper,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (isMine || canCome)
                    Semantics(
                      container: true,
                      button: true,
                      label: isMine ? text.callBack : text.join,
                      excludeSemantics: true,
                      child: Pressable(
                        onTap: caller.isJoining
                            ? null
                            : () {
                                Haptics.medium();
                                isMine
                                    ? caller.cancel()
                                    : widget.model.answer(call);
                              },
                        builder: (context, isDown) => Slab(
                          color: isMine ? FbdColors.ink : FbdColors.tierGold,
                          isDown: isDown,
                          lip: 5,
                          child: SizedBox(
                            height: 38,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Center(
                                child: isMine
                                    ? const FbdIcon(
                                        'close',
                                        size: 22,
                                        color: FbdColors.paper,
                                      )
                                    : PlainNumber(
                                        caller.isJoining
                                            ? '…'
                                            : nameUpperCase(text.join),
                                        size: 19,
                                        color: FbdColors.ink,
                                      ),
                              ),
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
  }

  /// Our own drawing, the same on every phone.
  Widget _emoji(String emoji, double size) => SvgPicture.asset(
    'assets/emojis/${LeagueChat.quick[emoji]}.svg',
    width: size,
    height: size,
    semanticsLabel: emoji,
  );

  Widget _message(LeagueMessage message, {required bool isFirst}) {
    final isMine = message.uid == widget.league.me;
    final club = widget.league.member(message.uid)?.club;
    final isEmoji = LeagueChat.quick.containsKey(message.text);
    return Padding(
      padding: EdgeInsets.only(top: isFirst ? 12 : 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: isMine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        spacing: 8,
        children: [
          if (!isMine)
            SizedBox(
              width: 34,
              height: isFirst ? 40 : 0,
              child: isFirst && club != null
                  ? ClubCrest(club, hasEdge: true)
                  : null,
            ),
          Flexible(
            child: isEmoji
                ? _emoji(message.text, 48)
                : Slab(
                    color: isMine ? const Color(0xFF1D4666) : FbdColors.ink,
                    lip: 4,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                      child: Text(
                        message.text,
                        style: FbdText.bodyM.copyWith(color: FbdColors.paper),
                      ),
                    ),
                  ),
          ),
          if (isMine) const SizedBox(width: 2) else const SizedBox(width: 30),
        ],
      ),
    );
  }
}
