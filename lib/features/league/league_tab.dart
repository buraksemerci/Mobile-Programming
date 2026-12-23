import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/haptics.dart';
import '../../app/stage.dart';
import '../../app/text.dart';
import '../../app/theme.dart';
import '../../app/widgets/choice.dart';
import '../../app/widgets/fbd_button.dart';
import '../../app/widgets/fbd_icon.dart';
import '../../app/widgets/halo.dart';
import '../../app/widgets/paper_scaffold.dart';
import '../../app/widgets/slab.dart';
import '../../core/models/league.dart';
import '../../core/models/side.dart';
import '../../services/lobby.dart';
import '../match/result_screen.dart';
import '../pack/pack_view.dart';
import '../social/friends_model.dart';
import 'league_chat.dart';
import 'league_cup_view.dart';
import 'league_model.dart';
import 'league_table.dart';

/// T3 · the league of the club: its table and its chat.
class LeagueTab extends StatelessWidget {
  const LeagueTab({
    super.key,
    required this.model,
    required this.open,
    this.friends,
  });

  /// Opens a screen once the menu has gone to its edges.
  final void Function(Route<void> route) open;

  /// Null while playing online is not set up.
  final LeagueModel? model;

  final FriendsModel? friends;

  @override
  Widget build(BuildContext context) => switch (model) {
    null => Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: _Trophy(child: InkTitle(context.text.soon)),
      ),
    ),
    final model => ListenableBuilder(
      listenable: Listenable.merge([model, model.caller, friends]),
      builder: (context, _) => switch (model.league) {
        final league? => _League(
          league: league,
          model: model,
          friends: friends,
          open: open,
        ),
        null when model.isMember => const Center(
          child: CircularProgressIndicator(color: FbdColors.ink),
        ),
        null => _Entry(model: model),
      },
    ),
  };
}

/// The trophy with [child] under it.
class _Trophy extends StatelessWidget {
  const _Trophy({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => StageSlide(
    from: AxisDirection.right,
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        Padding(padding: const EdgeInsets.only(top: 142), child: child),
        const Halo(
          color: FbdColors.ink,
          width: 8,
          edge: 3,
          child: FbdIcon('league', size: 150, color: FbdColors.tierGold),
        ),
      ],
    ),
  );
}

enum _Step { choose, found, join }

/// Without a league: found one or join one with its code.
class _Entry extends StatefulWidget {
  const _Entry({required this.model});

  final LeagueModel model;

  @override
  State<_Entry> createState() => _EntryState();
}

class _EntryState extends State<_Entry> {
  final _input = TextEditingController();
  _Step _step = _Step.choose;
  JoinError? _error;
  bool _isBusy = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _go(_Step step) => setState(() {
    _step = step;
    _error = null;
    _input.clear();
  });

  bool get _isValid => _step == _Step.join
      ? _input.text.length == League.codeLength
      : _input.text.trim().length >= League.minNameLength;

  Future<void> _send() async {
    if (!_isValid || _isBusy) return;
    setState(() {
      _isBusy = true;
      _error = null;
    });
    final words = _input.text.trim();
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      await (_step == _Step.join
          ? widget.model.join(words)
          : widget.model.found(words));
      Haptics.heavy();
    } on LobbyException catch (exception) {
      if (mounted) setState(() => _error = exception.error);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = context.text;
    if (_step == _Step.choose) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: _Trophy(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkTitle(text.tabLeague),
                const SizedBox(height: 22),
                FbdButton(text.leagueFound, onPressed: () => _go(_Step.found)),
                const SizedBox(height: 14),
                FbdButton(
                  text.leagueJoin,
                  style: FbdButtonStyle.secondary,
                  onPressed: () => _go(_Step.join),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final isCode = _step == _Step.join;
    // At the top, clear of the keyboard.
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Transform.translate(
              offset: const Offset(-12, 0),
              child: FbdIconButton(
                'close',
                label: text.close,
                onPressed: () => _go(_Step.choose),
              ),
            ),
          ),
          const SizedBox(height: 12),
          CustomPaint(
            painter: const SlabPainter(FbdColors.ink, lip: 0),
            child: TextField(
              controller: _input,
              autofocus: true,
              enabled: !_isBusy,
              autocorrect: false,
              enableSuggestions: false,
              textAlign: TextAlign.center,
              textCapitalization: isCode
                  ? TextCapitalization.characters
                  : TextCapitalization.words,
              inputFormatters: [
                LengthLimitingTextInputFormatter(
                  isCode ? League.codeLength : League.maxNameLength,
                ),
                if (isCode)
                  TextInputFormatter.withFunction(
                    (_, value) =>
                        value.copyWith(text: value.text.toUpperCase()),
                  ),
              ],
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _send(),
              style: FbdText.titleL.copyWith(
                fontSize: isCode ? 48 : 28,
                height: 1.2,
                letterSpacing: isCode ? 8 : 0,
                color: FbdColors.paper,
              ),
              cursorColor: FbdColors.accent,
              decoration: InputDecoration(
                labelText: isCode ? text.leagueCode : text.leagueName,
                labelStyle: FbdText.bodyM.copyWith(
                  color: FbdColors.disabledText,
                ),
                floatingLabelStyle: FbdText.labelM.copyWith(
                  color: FbdColors.paper,
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              ),
            ),
          ),
          if (_error case final error?)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                switch (error) {
                  JoinError.noRoom => text.errorNoLeague,
                  JoinError.full => text.errorLeagueFull,
                  JoinError.version => text.errorVersion,
                  JoinError.offline => text.errorOffline,
                },
                textAlign: TextAlign.center,
                style: FbdText.bodyM.copyWith(color: FbdColors.accent),
              ),
            ),
          const SizedBox(height: 16),
          FbdButton(
            isCode ? text.join : text.leagueFound,
            onPressed: _isValid && !_isBusy ? _send : null,
          ),
        ],
      ),
    );
  }
}

/// In a league: its name and code over the table or the chat.
class _League extends StatefulWidget {
  const _League({
    required this.league,
    required this.model,
    required this.friends,
    required this.open,
  });

  final League league;
  final LeagueModel model;
  final void Function(Route<void> route) open;
  final FriendsModel? friends;

  @override
  State<_League> createState() => _LeagueState();
}

enum _Part { table, cup, chat }

class _LeagueState extends State<_League> with WidgetsBindingObserver {
  _Part _part = _Part.table;

  /// The match that is on its way from the server.
  String? _opening;

  /// The bar shows the way out instead of the name.
  bool _isLeaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The keyboard comes or goes. The scaffold has already taken it off the
  /// height, so nothing else tells this part of the screen.
  @override
  void didChangeMetrics() => setState(() {});

  /// A match of the league, on the screen it ended with.
  Future<void> _openMatch(
    LeagueResult result,
    void Function(Route<void> route) open,
  ) async {
    final league = widget.league;
    final home = league.member(result.home)?.club;
    final away = league.member(result.away)?.club;
    if (_opening != null || home == null || away == null) return;
    setState(() => _opening = result.match);
    final (match, cards) = await widget.model.replay(result);
    if (!mounted) return;
    setState(() => _opening = null);
    open(
      StageRoute<void>(
        (context) => ResultScreen(
          clubs: {Side.home: home, Side.away: away},
          me: result.away == league.me ? Side.away : Side.home,
          isMine: result.home == league.me || result.away == league.me,
          result: match,
          players: {for (final card in cards) card.id: card},
          onAgain: null,
          onHome: () => Navigator.pop(context),
        ),
      ),
    );
  }

  /// The cup that is on has its own part; a past one its own screen.
  void _openCup(CupNews news) {
    if (news.cup.winner == null) return setState(() => _part = _Part.cup);
    widget.open(
      StageRoute<void>(
        (context) => CupScreen(
          league: widget.league,
          cup: news.cup,
          onMatch: (context, result) => _openMatch(
            result,
            (route) => Stage.maybeOf(context)?.open(route),
          ),
        ),
      ),
    );
  }

  Future<void> _leave() async {
    try {
      await widget.model.leave();
    } on LobbyException {
      if (mounted) setState(() => _isLeaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = context.text, league = widget.league;
    final isTyping = View.of(context).viewInsets.bottom > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StageSlide(from: AxisDirection.up, child: _header(text)),
          if (!isTyping) ...[
            const SizedBox(height: 10),
            StageSlide(
              from: AxisDirection.left,
              delay: .05,
              child: SizedBox(
                height: 48,
                child: Row(
                  spacing: 8,
                  children: [
                    for (final part in _Part.values)
                      Expanded(
                        child: Stack(
                          clipBehavior: Clip.none,
                          fit: StackFit.expand,
                          children: [
                            Choice(
                              switch (part) {
                                _Part.table => text.leagueTable,
                                _Part.cup => text.leagueCup,
                                _Part.chat => text.leagueChat,
                              },
                              isSelected: _part == part,
                              onTap: () => setState(() => _part = part),
                            ),
                            if (_part != part &&
                                switch (part) {
                                  _Part.table => false,
                                  _Part.cup => widget.model.tie != null,
                                  _Part.chat => widget.model.hasNews,
                                })
                              const Positioned(
                                right: -7,
                                top: -9,
                                child: NewBadge(size: 24),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Expanded(
            child: StageSlide(
              from: AxisDirection.right,
              delay: .1,
              child: switch (_part) {
                _Part.table => LeagueTable(
                  league: league,
                  friends: widget.friends,
                ),
                _Part.cup => LeagueCupView(
                  league: league,
                  model: widget.model,
                  onMatch: (result) => _openMatch(result, widget.open),
                ),
                _Part.chat => LeagueChat(
                  league: league,
                  model: widget.model,
                  isTyping: isTyping,
                  opening: _opening,
                  onMatch: (result) => _openMatch(result, widget.open),
                  onCup: _openCup,
                ),
              },
            ),
          ),
        ],
      ),
    );
  }

  /// The trophy sticks out of an ink bar with the name and the code. A tap
  /// copies the code and offers the way out.
  Widget _header(AppText text) => SizedBox(
    height: 84,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        const Positioned(
          left: 26,
          right: 0,
          top: 14,
          height: 58,
          child: InkBar(),
        ),
        const Positioned(
          left: 0,
          top: 2,
          child: Halo(
            color: FbdColors.ink,
            child: FbdIcon('league', size: 80, color: FbdColors.tierGold),
          ),
        ),
        Positioned(
          left: 96,
          right: 12,
          top: 14,
          height: 58,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              Haptics.select();
              Clipboard.setData(ClipboardData(text: widget.league.code));
              setState(() => _isLeaving = !_isLeaving);
            },
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      nameUpperCase(widget.league.name),
                      style: FbdText.titleM.copyWith(
                        fontSize: 24,
                        color: FbdColors.paper,
                      ),
                    ),
                  ),
                ),
                if (_isLeaving)
                  Pressable(
                    onTap: _leave,
                    builder: (context, isDown) => Slab(
                      color: FbdColors.accent,
                      isDown: isDown,
                      lip: 5,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Text(
                          nameUpperCase(text.leavePlace),
                          style: FbdText.titleM.copyWith(
                            fontSize: 16,
                            color: FbdColors.paper,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        nameUpperCase(text.leagueCode),
                        style: FbdText.labelS.copyWith(
                          color: FbdColors.disabledText,
                        ),
                      ),
                      Text(
                        widget.league.code,
                        style: FbdText.titleM.copyWith(
                          letterSpacing: 2,
                          color: FbdColors.tierGold,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
