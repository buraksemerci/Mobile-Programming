import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_text_en.dart';
import 'app_text_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppText
/// returned by `AppText.of(context)`.
///
/// Applications need to include `AppText.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_text.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppText.localizationsDelegates,
///   supportedLocales: AppText.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppText.supportedLocales
/// property.
abstract class AppText {
  AppText(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppText of(BuildContext context) {
    return Localizations.of<AppText>(context, AppText)!;
  }

  static const LocalizationsDelegate<AppText> delegate = _AppTextDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('tr'),
  ];

  /// No description provided for @tabPlay.
  ///
  /// In en, this message translates to:
  /// **'PLAY'**
  String get tabPlay;

  /// No description provided for @tabKeeper.
  ///
  /// In en, this message translates to:
  /// **'KEEPER'**
  String get tabKeeper;

  /// No description provided for @tabLeague.
  ///
  /// In en, this message translates to:
  /// **'LEAGUE'**
  String get tabLeague;

  /// No description provided for @soon.
  ///
  /// In en, this message translates to:
  /// **'SOON'**
  String get soon;

  /// No description provided for @rules.
  ///
  /// In en, this message translates to:
  /// **'RULES'**
  String get rules;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'PLAY'**
  String get play;

  /// No description provided for @ticketNumber.
  ///
  /// In en, this message translates to:
  /// **'NO.'**
  String get ticketNumber;

  /// No description provided for @playFriend.
  ///
  /// In en, this message translates to:
  /// **'Play a friend'**
  String get playFriend;

  /// No description provided for @practice.
  ///
  /// In en, this message translates to:
  /// **'Practice vs bot'**
  String get practice;

  /// No description provided for @wonShort.
  ///
  /// In en, this message translates to:
  /// **'W'**
  String get wonShort;

  /// No description provided for @drawnShort.
  ///
  /// In en, this message translates to:
  /// **'D'**
  String get drawnShort;

  /// No description provided for @lostShort.
  ///
  /// In en, this message translates to:
  /// **'L'**
  String get lostShort;

  /// No description provided for @played.
  ///
  /// In en, this message translates to:
  /// **'PLAYED'**
  String get played;

  /// No description provided for @goalsPerMatch.
  ///
  /// In en, this message translates to:
  /// **'GOALS / MATCH'**
  String get goalsPerMatch;

  /// No description provided for @cleanSheets.
  ///
  /// In en, this message translates to:
  /// **'CLEAN SHEETS'**
  String get cleanSheets;

  /// No description provided for @longestRun.
  ///
  /// In en, this message translates to:
  /// **'BEST RUN'**
  String get longestRun;

  /// No description provided for @biggestWin.
  ///
  /// In en, this message translates to:
  /// **'BIGGEST WIN'**
  String get biggestWin;

  /// No description provided for @won.
  ///
  /// In en, this message translates to:
  /// **'WON'**
  String get won;

  /// No description provided for @drawn.
  ///
  /// In en, this message translates to:
  /// **'DRAWN'**
  String get drawn;

  /// No description provided for @lost.
  ///
  /// In en, this message translates to:
  /// **'LOST'**
  String get lost;

  /// No description provided for @editClub.
  ///
  /// In en, this message translates to:
  /// **'Edit club'**
  String get editClub;

  /// No description provided for @noMatches.
  ///
  /// In en, this message translates to:
  /// **'NO MATCHES YET'**
  String get noMatches;

  /// No description provided for @penaltiesShort.
  ///
  /// In en, this message translates to:
  /// **'PEN'**
  String get penaltiesShort;

  /// No description provided for @yourClub.
  ///
  /// In en, this message translates to:
  /// **'YOUR CLUB'**
  String get yourClub;

  /// No description provided for @clubName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get clubName;

  /// No description provided for @clubCode.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get clubCode;

  /// No description provided for @saveClub.
  ///
  /// In en, this message translates to:
  /// **'Save club'**
  String get saveClub;

  /// No description provided for @designCrest.
  ///
  /// In en, this message translates to:
  /// **'Design your crest'**
  String get designCrest;

  /// No description provided for @crestShape.
  ///
  /// In en, this message translates to:
  /// **'SHAPE'**
  String get crestShape;

  /// No description provided for @crestPattern.
  ///
  /// In en, this message translates to:
  /// **'PATTERN'**
  String get crestPattern;

  /// No description provided for @crestColours.
  ///
  /// In en, this message translates to:
  /// **'COLOURS'**
  String get crestColours;

  /// No description provided for @crestIcon.
  ///
  /// In en, this message translates to:
  /// **'ICON'**
  String get crestIcon;

  /// No description provided for @crestDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get crestDone;

  /// No description provided for @randomCrest.
  ///
  /// In en, this message translates to:
  /// **'Random crest'**
  String get randomCrest;

  /// No description provided for @ruleCoins.
  ///
  /// In en, this message translates to:
  /// **'Coins for the whole draft'**
  String get ruleCoins;

  /// No description provided for @ruleCards.
  ///
  /// In en, this message translates to:
  /// **'Cards, one at a time'**
  String get ruleCards;

  /// No description provided for @rulePlayers.
  ///
  /// In en, this message translates to:
  /// **'Players for each club'**
  String get rulePlayers;

  /// No description provided for @ruleSubstitutes.
  ///
  /// In en, this message translates to:
  /// **'Substitutes, to bring on at half time'**
  String get ruleSubstitutes;

  /// No description provided for @ruleSeconds.
  ///
  /// In en, this message translates to:
  /// **'Seconds to answer a bid'**
  String get ruleSeconds;

  /// No description provided for @ruleFree.
  ///
  /// In en, this message translates to:
  /// **'Coins if nobody bids'**
  String get ruleFree;

  /// No description provided for @free.
  ///
  /// In en, this message translates to:
  /// **'FREE'**
  String get free;

  /// No description provided for @ready.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get ready;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @tap.
  ///
  /// In en, this message translates to:
  /// **'TAP'**
  String get tap;

  /// No description provided for @press.
  ///
  /// In en, this message translates to:
  /// **'Press'**
  String get press;

  /// No description provided for @possession.
  ///
  /// In en, this message translates to:
  /// **'Possession'**
  String get possession;

  /// No description provided for @counter.
  ///
  /// In en, this message translates to:
  /// **'Counter'**
  String get counter;

  /// No description provided for @fast.
  ///
  /// In en, this message translates to:
  /// **'FAST'**
  String get fast;

  /// No description provided for @technical.
  ///
  /// In en, this message translates to:
  /// **'TECHNICAL'**
  String get technical;

  /// No description provided for @physical.
  ///
  /// In en, this message translates to:
  /// **'PHYSICAL'**
  String get physical;

  /// No description provided for @leader.
  ///
  /// In en, this message translates to:
  /// **'LEADER'**
  String get leader;

  /// No description provided for @attackShort.
  ///
  /// In en, this message translates to:
  /// **'ATK'**
  String get attackShort;

  /// No description provided for @passShort.
  ///
  /// In en, this message translates to:
  /// **'PAS'**
  String get passShort;

  /// No description provided for @defenceShort.
  ///
  /// In en, this message translates to:
  /// **'DEF'**
  String get defenceShort;

  /// No description provided for @substitute.
  ///
  /// In en, this message translates to:
  /// **'SUB'**
  String get substitute;

  /// No description provided for @allOut.
  ///
  /// In en, this message translates to:
  /// **'All out'**
  String get allOut;

  /// No description provided for @cameOn.
  ///
  /// In en, this message translates to:
  /// **'ON'**
  String get cameOn;

  /// No description provided for @partPlayers.
  ///
  /// In en, this message translates to:
  /// **'PLAYERS'**
  String get partPlayers;

  /// No description provided for @partChemistry.
  ///
  /// In en, this message translates to:
  /// **'CHEMISTRY'**
  String get partChemistry;

  /// No description provided for @partTactic.
  ///
  /// In en, this message translates to:
  /// **'TACTIC'**
  String get partTactic;

  /// No description provided for @wordInterception.
  ///
  /// In en, this message translates to:
  /// **'PASS CUT'**
  String get wordInterception;

  /// No description provided for @wordBlock.
  ///
  /// In en, this message translates to:
  /// **'BLOCKED'**
  String get wordBlock;

  /// No description provided for @wordFoul.
  ///
  /// In en, this message translates to:
  /// **'FOUL'**
  String get wordFoul;

  /// No description provided for @wordClearance.
  ///
  /// In en, this message translates to:
  /// **'CLEARED'**
  String get wordClearance;

  /// No description provided for @wordPost.
  ///
  /// In en, this message translates to:
  /// **'POST'**
  String get wordPost;

  /// No description provided for @wordCorner.
  ///
  /// In en, this message translates to:
  /// **'CORNER'**
  String get wordCorner;

  /// No description provided for @wordShot.
  ///
  /// In en, this message translates to:
  /// **'SHOT'**
  String get wordShot;

  /// No description provided for @goalShout.
  ///
  /// In en, this message translates to:
  /// **'GOOOOOAL'**
  String get goalShout;

  /// No description provided for @ownGoalShort.
  ///
  /// In en, this message translates to:
  /// **'OG'**
  String get ownGoalShort;

  /// No description provided for @statShots.
  ///
  /// In en, this message translates to:
  /// **'SHOTS'**
  String get statShots;

  /// No description provided for @statPossession.
  ///
  /// In en, this message translates to:
  /// **'POSSESSION'**
  String get statPossession;

  /// No description provided for @statTackles.
  ///
  /// In en, this message translates to:
  /// **'BALLS WON'**
  String get statTackles;

  /// No description provided for @statPasses.
  ///
  /// In en, this message translates to:
  /// **'PASSES'**
  String get statPasses;

  /// No description provided for @statCorners.
  ///
  /// In en, this message translates to:
  /// **'CORNERS'**
  String get statCorners;

  /// No description provided for @manOfTheMatch.
  ///
  /// In en, this message translates to:
  /// **'MAN OF THE MATCH'**
  String get manOfTheMatch;

  /// No description provided for @rematch.
  ///
  /// In en, this message translates to:
  /// **'Rematch'**
  String get rematch;

  /// No description provided for @pitch.
  ///
  /// In en, this message translates to:
  /// **'Pitch'**
  String get pitch;

  /// No description provided for @kickOff.
  ///
  /// In en, this message translates to:
  /// **'KICK-OFF'**
  String get kickOff;

  /// No description provided for @goal.
  ///
  /// In en, this message translates to:
  /// **'GOAL'**
  String get goal;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'SAVED'**
  String get saved;

  /// No description provided for @wide.
  ///
  /// In en, this message translates to:
  /// **'WIDE'**
  String get wide;

  /// No description provided for @penalties.
  ///
  /// In en, this message translates to:
  /// **'Penalties'**
  String get penalties;

  /// No description provided for @halfTime.
  ///
  /// In en, this message translates to:
  /// **'HALF TIME'**
  String get halfTime;

  /// No description provided for @extraTime.
  ///
  /// In en, this message translates to:
  /// **'EXTRA TIME'**
  String get extraTime;

  /// No description provided for @fullTime.
  ///
  /// In en, this message translates to:
  /// **'FULL TIME'**
  String get fullTime;

  /// No description provided for @youWin.
  ///
  /// In en, this message translates to:
  /// **'YOU WIN'**
  String get youWin;

  /// No description provided for @youLose.
  ///
  /// In en, this message translates to:
  /// **'YOU LOSE'**
  String get youLose;

  /// No description provided for @draw.
  ///
  /// In en, this message translates to:
  /// **'DRAW'**
  String get draw;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @playAgain.
  ///
  /// In en, this message translates to:
  /// **'Play again'**
  String get playAgain;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @join.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get join;

  /// No description provided for @normalMatch.
  ///
  /// In en, this message translates to:
  /// **'MATCH'**
  String get normalMatch;

  /// No description provided for @finalMatch.
  ///
  /// In en, this message translates to:
  /// **'FINAL'**
  String get finalMatch;

  /// No description provided for @yourCode.
  ///
  /// In en, this message translates to:
  /// **'YOUR CODE'**
  String get yourCode;

  /// No description provided for @friendCode.
  ///
  /// In en, this message translates to:
  /// **'Friend\'s code'**
  String get friendCode;

  /// No description provided for @errorNoRoom.
  ///
  /// In en, this message translates to:
  /// **'No game with this code'**
  String get errorNoRoom;

  /// No description provided for @errorFull.
  ///
  /// In en, this message translates to:
  /// **'This game is full'**
  String get errorFull;

  /// No description provided for @errorVersion.
  ///
  /// In en, this message translates to:
  /// **'Both of you need the latest version'**
  String get errorVersion;

  /// No description provided for @errorOffline.
  ///
  /// In en, this message translates to:
  /// **'No connection'**
  String get errorOffline;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'SETTINGS'**
  String get settings;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @vibration.
  ///
  /// In en, this message translates to:
  /// **'Vibration'**
  String get vibration;

  /// No description provided for @playTutorial.
  ///
  /// In en, this message translates to:
  /// **'Play the tutorial'**
  String get playTutorial;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @leave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leave;

  /// No description provided for @lessonCard.
  ///
  /// In en, this message translates to:
  /// **'ONE CARD AT A TIME'**
  String get lessonCard;

  /// No description provided for @lessonBid.
  ///
  /// In en, this message translates to:
  /// **'BID FOR HIM'**
  String get lessonBid;

  /// No description provided for @lessonTimer.
  ///
  /// In en, this message translates to:
  /// **'NO ANSWER? HE\'S YOURS'**
  String get lessonTimer;

  /// No description provided for @lessonCoins.
  ///
  /// In en, this message translates to:
  /// **'30 COINS FOR 8 PLAYERS'**
  String get lessonCoins;

  /// No description provided for @lessonRival.
  ///
  /// In en, this message translates to:
  /// **'RED: YOUR RIVAL LEADS'**
  String get lessonRival;

  /// No description provided for @lessonJump.
  ///
  /// In en, this message translates to:
  /// **'JUMP OVER HIM'**
  String get lessonJump;

  /// No description provided for @lessonWait.
  ///
  /// In en, this message translates to:
  /// **'NOT WORTH IT? JUST WAIT'**
  String get lessonWait;

  /// No description provided for @lessonFree.
  ///
  /// In en, this message translates to:
  /// **'NOBODY BID: FREE'**
  String get lessonFree;

  /// No description provided for @lessonSwap.
  ///
  /// In en, this message translates to:
  /// **'SWAP THEM'**
  String get lessonSwap;

  /// No description provided for @lessonBench.
  ///
  /// In en, this message translates to:
  /// **'BRING THEM ON AT HALF TIME'**
  String get lessonBench;

  /// No description provided for @lessonTactic.
  ///
  /// In en, this message translates to:
  /// **'PICK WHAT SUITS YOUR TEAM'**
  String get lessonTactic;

  /// No description provided for @lessonReady.
  ///
  /// In en, this message translates to:
  /// **'LOCK IT IN'**
  String get lessonReady;

  /// Name of a keeper boost; name is the fallback
  ///
  /// In en, this message translates to:
  /// **'{id, select, safe_hands{SAFE HANDS} sweeper{SWEEPER} spot_reader{SPOT READER} other{{name}}}'**
  String boost(String id, String name);

  /// No description provided for @bid.
  ///
  /// In en, this message translates to:
  /// **'Bid {amount}'**
  String bid(int amount);

  /// Slides across the table when every card is sold.
  ///
  /// In en, this message translates to:
  /// **'DRAFT COMPLETE'**
  String get draftDone;

  /// Under my crest while a rival is looked for.
  ///
  /// In en, this message translates to:
  /// **'Finding a rival'**
  String get searching;

  /// No description provided for @leagueFound.
  ///
  /// In en, this message translates to:
  /// **'Found a league'**
  String get leagueFound;

  /// No description provided for @leagueJoin.
  ///
  /// In en, this message translates to:
  /// **'Join with a code'**
  String get leagueJoin;

  /// No description provided for @leagueName.
  ///
  /// In en, this message translates to:
  /// **'League name'**
  String get leagueName;

  /// No description provided for @leagueCode.
  ///
  /// In en, this message translates to:
  /// **'League code'**
  String get leagueCode;

  /// No description provided for @leagueTable.
  ///
  /// In en, this message translates to:
  /// **'TABLE'**
  String get leagueTable;

  /// No description provided for @leagueChat.
  ///
  /// In en, this message translates to:
  /// **'CHAT'**
  String get leagueChat;

  /// No description provided for @leavePlace.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get leavePlace;

  /// No description provided for @playedShort.
  ///
  /// In en, this message translates to:
  /// **'P'**
  String get playedShort;

  /// No description provided for @differenceShort.
  ///
  /// In en, this message translates to:
  /// **'GD'**
  String get differenceShort;

  /// No description provided for @pointsShort.
  ///
  /// In en, this message translates to:
  /// **'PTS'**
  String get pointsShort;

  /// No description provided for @wantsMatch.
  ///
  /// In en, this message translates to:
  /// **'WANTS A MATCH'**
  String get wantsMatch;

  /// No description provided for @message.
  ///
  /// In en, this message translates to:
  /// **'Message'**
  String get message;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @accept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get accept;

  /// No description provided for @decline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get decline;

  /// No description provided for @errorNoLeague.
  ///
  /// In en, this message translates to:
  /// **'No league with this code'**
  String get errorNoLeague;

  /// No description provided for @errorLeagueFull.
  ///
  /// In en, this message translates to:
  /// **'The league is full'**
  String get errorLeagueFull;

  /// No description provided for @leagueCup.
  ///
  /// In en, this message translates to:
  /// **'CUP'**
  String get leagueCup;

  /// No description provided for @callMatch.
  ///
  /// In en, this message translates to:
  /// **'Ask for a match'**
  String get callMatch;

  /// No description provided for @callBack.
  ///
  /// In en, this message translates to:
  /// **'Take back'**
  String get callBack;

  /// No description provided for @looksForMatch.
  ///
  /// In en, this message translates to:
  /// **'LOOKS FOR A MATCH'**
  String get looksForMatch;

  /// No description provided for @cupMatch.
  ///
  /// In en, this message translates to:
  /// **'CUP MATCH'**
  String get cupMatch;

  /// No description provided for @cupFound.
  ///
  /// In en, this message translates to:
  /// **'Found a cup'**
  String get cupFound;

  /// No description provided for @cupStart.
  ///
  /// In en, this message translates to:
  /// **'Make the draw'**
  String get cupStart;

  /// No description provided for @cupJoin.
  ///
  /// In en, this message translates to:
  /// **'Join the cup'**
  String get cupJoin;

  /// No description provided for @cupEnd.
  ///
  /// In en, this message translates to:
  /// **'End the cup'**
  String get cupEnd;

  /// No description provided for @cupWait.
  ///
  /// In en, this message translates to:
  /// **'WAITING FOR A RIVAL'**
  String get cupWait;

  /// No description provided for @cupChampion.
  ///
  /// In en, this message translates to:
  /// **'CHAMPION'**
  String get cupChampion;

  /// No description provided for @callAccepted.
  ///
  /// In en, this message translates to:
  /// **'YOUR MATCH IS ON'**
  String get callAccepted;

  /// No description provided for @friends.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get friends;

  /// No description provided for @friendCode6.
  ///
  /// In en, this message translates to:
  /// **'Friend code'**
  String get friendCode6;

  /// No description provided for @myCode.
  ///
  /// In en, this message translates to:
  /// **'YOUR CODE'**
  String get myCode;

  /// No description provided for @addFriend.
  ///
  /// In en, this message translates to:
  /// **'Add a friend'**
  String get addFriend;

  /// No description provided for @removeFriend.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get removeFriend;

  /// No description provided for @askMatch.
  ///
  /// In en, this message translates to:
  /// **'Invite to a match'**
  String get askMatch;

  /// No description provided for @errorNoFriend.
  ///
  /// In en, this message translates to:
  /// **'Nobody has this code'**
  String get errorNoFriend;

  /// No description provided for @leaveMatch.
  ///
  /// In en, this message translates to:
  /// **'LEAVE THE MATCH?'**
  String get leaveMatch;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @music.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get music;

  /// No description provided for @sound.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get sound;

  /// No description provided for @cupNews.
  ///
  /// In en, this message translates to:
  /// **'NEW CUP'**
  String get cupNews;

  /// No description provided for @cupDrawn.
  ///
  /// In en, this message translates to:
  /// **'THE DRAW IS MADE'**
  String get cupDrawn;
}

class _AppTextDelegate extends LocalizationsDelegate<AppText> {
  const _AppTextDelegate();

  @override
  Future<AppText> load(Locale locale) {
    return SynchronousFuture<AppText>(lookupAppText(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppTextDelegate old) => false;
}

AppText lookupAppText(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppTextEn();
    case 'tr':
      return AppTextTr();
  }

  throw FlutterError(
    'AppText.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
