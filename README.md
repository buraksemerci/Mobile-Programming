# Football Blind Draft

MTM4681 Mobile Programming · Semester Project · Yıldız Technical University · Fall 2026 · **Team 21**

Repository: https://github.com/buraksemerci/Mobile-Programming

A 1v1 mobile football game made with Flutter. Fictional player cards are revealed one at a time and both players bid on each card without knowing what comes next. Each builds a squad from the same 30 coins, sets it up on the pitch, and then watches the two teams play a live match.

![Main menu, draft, team set-up, live match, penalties and league chat](docs/screens.png)

**Demo video:** [docs/demo-video.mp4](docs/demo-video.mp4) (4:53). It shows a first launch, then one cup match filmed on two phones at the same time.

## How a match works

1. **Blind draft.** 16 cards, 30 coins and 8 players for each club: six starters and two substitutes. One player opens a card, then either can outbid the other. A card nobody bids on goes to its opener for free.
2. **Team set-up.** Choose a formation and a tactic, and place the players. The team score comes from ratings, positions, chemistry and tactic.
3. **Live match.** Two teams of seven play on the pitch. At half time you can make substitutions, change the plan or go all out.
4. **Penalties.** A draw goes to a shoot-out that you play yourself: swipe to shoot, then swipe to save.

Finals and cup matches use 18 cards, a third substitute, and extra time before penalties.

## Features

- **Opening story:** a comic strip in which you name your goalkeeper, found your club, design its crest and play a guided first match
- **Three ways to play:** against the bot, against a friend with a room code or an invitation, or inside a league
- **Leagues:** up to 20 clubs, with a table, a chat, open match requests and a knock-out cup for up to 8 clubs
- **Goalkeeper:** 20 boosts, three used in each match; new ones and their levels come from packs you win
- **Club page:** record, statistics and the details of past matches
- **Turkish and English**, music, sound effects, vibration and five pitch colours

The PLAY button currently always finds a bot club. Matches against real people start from the friends list, a room code or a league.

## Team

| Member | GitHub | Milestone 1 | Final |
|---|---|---|---|
| Kadir Burak Semerci | [@buraksemerci](https://github.com/buraksemerci) | K1 · Design language and design justification | F5 · Main game structure and submission |
| İlayda Sokur | [@ilaydasokur0](https://github.com/ilaydasokur0) | K2 · User flow and onboarding screens | F1 · Crest editor |
| Yakup Akarsu | [@yakupakarsu](https://github.com/yakupakarsu) | K3 · Keeper and matchmaking screens | F3 · Club statistics and match details |
| Behlül Kendirli | [@Behlul-Kendirli](https://github.com/Behlul-Kendirli) | K4 · Tab screens, team set-up, match and result wireframes | F4 · Penalty shoot-out scene |
| Emre Şahin Atak | [@emresahinatak](https://github.com/emresahinatak) | K5 · Architecture, prototype and submission | F2 · Goalkeeper boosts |

The task list is in [TODO.md](TODO.md). Some of this work was later moved to other screens: boost selection is now in the Keeper tab, and club statistics open from the crest in the main menu.

**AI assistance.** We used AI assistants, mainly [Claude Code](https://claude.com/claude-code), for planning, design, documentation and code. Each member is responsible for their own part.

## What changed after Milestone 1

The Milestone 1 documents below are kept as we submitted them. These are the decisions we changed while building and testing the game.

| Topic | Milestone 1 | Final | Why |
|---|---|---|---|
| Squad | 12 cards, 6 players each | 16 cards, 8 players each (finals: 18 and 9) | Substitutes give the second half its own decisions |
| Bidding time | 3 s for the opener, then 5 s | 2 s, then 4 s | The draft felt slow when we played it |
| Match | Goals drawn from a Poisson model, told as text | A match engine moves 14 players on a live pitch | Watching the match is more exciting than reading it |
| Half time | None, one plan for the whole match | Substitutions, new formation and tactic, "all out" | A way back for the player who is behind |
| Tiredness | None | Players tire; gold cards most, bronze cards least | Cheaper cards are worth having too |
| Penalties | Simulated | Played by both players, in turns | The deciding moment should be in the players' hands |
| Server | Firestore and Cloud Functions | Firebase Realtime Database with security rules | Works on the free plan; a match only needs a short list of bids |
| Finding a rival | Random matchmaking queue | Room codes, friends and leagues | Our players are people who know each other |
| First launch | Two forms for club and crest | A comic story with a guided first match | It teaches the game while you set up your club |
| Goalkeeper boosts | Unlocked by matches played | Collected from packs, with rarity and levels | A reward for every win |
| Navigation | Play, Club, Matches, Rules | Keeper, Play, League | Club and matches open from the crest, rules from settings |
| Extra | Not planned | Leagues, chat, cups, friends, packs, sound | Reasons to come back and play with friends |

The interfaces in the architecture document also have new names in the code:

| Milestone 1 | Final |
|---|---|
| `GameService` | `MatchRoom` (one match), `Lobby`, `Friends` and `Leagues` |
| `MatchSimulator` | `MatchRun` and `MatchEngine` |
| `TeamRepository` | `GameStore` |
| `PlayerRepository` | `player_pool.dart` |

## Architecture

The app follows **MVVM**. Screens draw and pass on taps, view models hold the state of the larger screens, and the rules of the game are plain Dart that can be tested without a phone.

| Folder | Contents |
|---|---|
| `lib/app` | App shell, theme, sounds and shared widgets |
| `lib/core` | Cards, clubs, bidding rules, bot, match engine and penalties, without any interface code |
| `lib/features` | One folder for each part of the game: `story`, `draft`, `plan`, `match`, `keeper`, `pack`, `league`, `social` and others |
| `lib/services` | Saved data, match rooms, friends and leagues |
| `lib/l10n` | Turkish and English texts |
| `firebase` | Security rules of the database |
| `test` | Unit and screen tests |
| `tool` | Scripts that measure game balance and network delay |

**Same screens, any opponent.** The match screens only know the `MatchRoom` interface. `BotMatchRoom` and `OnlineMatchRoom` both implement it.

**Online play.** Players sign in anonymously, without a form. The room stores the bids, plans and penalty choices, and both phones work out the same draft and the same match from them, using the server clock and a shared random seed. The security rules let only the two players write to a room, and keep each plan hidden until both are in. A player who stays away for 15 seconds loses 3-0.

## Running the game

Requirements: Flutter 3.47.9 (stable) and an iPhone, an Android phone, a simulator or Chrome.

```bash
git clone https://github.com/buraksemerci/Mobile-Programming.git
cd Mobile-Programming
flutter pub get
flutter run
```

**Online play needs Firebase keys, which are not in this repository.** Without them everything else works: the story, matches against the bot, penalties, packs and the keeper. To play online, copy `firebase.example.json` to `firebase.local.json`, fill in the values of a Firebase project that uses the rules in `firebase/database.rules.json`, and run on iOS or Android:

```bash
flutter run --dart-define-from-file=firebase.local.json
```

Tests:

```bash
flutter test
```

## Milestone 1 documents

| Deliverable | Link |
|---|---|
| Design justification | [docs/design-justification.pdf](docs/design-justification.pdf) |
| User flow diagram | [docs/user-flow.pdf](docs/user-flow.pdf) |
| Architecture and protocols | [docs/architecture-and-protocols.pdf](docs/architecture-and-protocols.pdf) |
| Design system (Figma) | [FBD · Design System](https://www.figma.com/design/bgRDmCYy631F1EfBLtXsdc) |
| Wireframes (Figma) | [FBD · Screens → Wireframes](https://www.figma.com/design/UUI6I7TsTDcTG6pM34elUJ?node-id=1-2) |
| Mockups (Figma) | [FBD · Screens → Mockups](https://www.figma.com/design/UUI6I7TsTDcTG6pM34elUJ?node-id=0-1) |
| Prototype (Figma) | [Play the prototype](https://www.figma.com/proto/UUI6I7TsTDcTG6pM34elUJ?node-id=62-1525&starting-point-node-id=62%3A1525) |

## Credits

All players and clubs are fictional. Fonts: Anton, Inter and IBM Plex Mono (SIL Open Font License, see `assets/fonts`). The music, sound effects and emojis were made for this game.
