import 'package:flutter/widgets.dart';

/// The words of the story. They move to the language files once the story is
/// settled. No name gets an ending, so that every name fits.
class StoryWords {
  const StoryWords._(this._w);

  static StoryWords of(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'tr' ? _tr : _en;

  final Map<String, String> _w;

  String get night => _w['night']!;
  String get kick => _w['kick']!;
  String get save => _w['save']!;
  String get how => _w['how']!;
  String get nextDay => _w['nextDay']!;
  String get paper => _w['paper']!;
  String get newKeeper => _w['newKeeper']!;
  String get keeperName => _w['keeperName']!;
  String get print => _w['print']!;
  String get newsOut => _w['newsOut']!;
  String get ring => _w['ring']!;
  String call(String keeper) => _w['call']!.replaceFirst('*', keeper);
  String get whoIsHe => _w['whoIsHe']!;
  String get nextMorning => _w['nextMorning']!;
  String get ofTheYear => _w['ofTheYear']!;
  String get whichClub => _w['whichClub']!;
  String wants(String keeper) => _w['wants']!.replaceFirst('*', keeper);
  String get onTheNews => _w['onTheNews']!;
  String get breaking => _w['breaking']!;
  String get deal => _w['deal']!;
  String get signHere => _w['signHere']!;
  String get clubName => _w['clubName']!;
  String get design => _w['design']!;
  String get agree => _w['agree']!;
  String get getHim => _w['getHim']!;
  String get transfer => _w['transfer']!;
  String get whereToSign => _w['whereToSign']!;
  String get contract => _w['contract']!;
  String get keeperPage => _w['keeperPage']!;
  String get clubPage => _w['clubPage']!;
  String get done => _w['done']!;
  String get forever => _w['forever']!;
  String get sign => _w['sign']!;
  String get signed => _w['signed']!;
  String get click => _w['click']!;
  String get theDay => _w['theDay']!;
  String get firstTime => _w['firstTime']!;
  String get teamsOut => _w['teamsOut']!;
  String get pick => _w['pick']!;
  String get common => _w['common']!;
  String get rare => _w['rare']!;
  String get epic => _w['epic']!;
  String get legendary => _w['legendary']!;
  String get firstPack => _w['firstPack']!;
  String get open => _w['open']!;
  String get gift => _w['gift']!;
  String get toMenu => _w['toMenu']!;
  String get openGift => _w['openGift']!;
  String get improve => _w['improve']!;
  String get upgrade => _w['upgrade']!;
  String get equip => _w['equip']!;
  String get level => _w['level']!;
  String get hours => _w['hours']!;
  String get ready => _w['ready']!;

  static const _tr = StoryWords._({
    'night': 'YAĞMURLU BİR GECE, ALT LİG',
    'kick': 'GÜM!',
    'save': 'TAK!',
    'how': 'BUNU NASIL\nÇIKARDI?!',
    'nextDay': 'ERTESİ GÜN, MANŞETLERDE…',
    'paper': 'FUTBOL POSTASI',
    'newKeeper': 'ALT LİGDE BİR DUVAR',
    'keeperName': 'KALECİNİN ADI',
    'print': 'Baskıya ver',
    'newsOut': 'HABER YAYILINCA…',
    'ring': 'ZIRR!',
    'call': 'BAŞKANIM!\n*!\nHEMEN ALMALIYIZ!',
    'clubName': 'KULÜBÜN ADI',
    'design': 'Armanı tasarla',
    'agree': 'Kulüp hazır',
    'getHim': 'TAMAMDIR!\nGETİRİN\nO ÇOCUĞU!',
    'whoIsHe': 'KİM BU KALECİ?',
    'nextMorning': 'ERTESİ SABAH…',
    'ofTheYear': 'NE?! BU OLURSA\nYILIN TRANSFERİ!',
    'whichClub': 'O KULÜP',
    'wants': '* ADLI KALECİYİ İSTİYOR',
    'onTheNews': 'BİR GÜN SONRA, HABERLERDE…',
    'breaking': 'SON DAKİKA',
    'deal': 'ANLAŞMA TAMAM!',
    'signHere': 'BURAYI İMZALA',
    'transfer': 'TRANSFER BOMBASI',
    'whereToSign': 'NEREYİ\nİMZALIYORUM?',
    'contract': 'SÖZLEŞME',
    'keeperPage': 'KALECİ',
    'clubPage': 'KULÜP',
    'done': 'Tamam',
    'forever': 'İMZADAN SONRA DEĞİŞMEZ',
    'sign': 'İmzala',
    'signed': 'İMZALANDI',
    'click': 'ÇAT!',
    'theDay': 'VE O GÜN GELDİ ÇATTI…',
    'firstTime': 'İLK KEZ SAHADA',
    'teamsOut': 'TAKIMLAR SAHAYA ÇIKIYOR…',
    'pick': 'KADRONU KUR!',
    'common': 'YAYGIN',
    'rare': 'NADİR',
    'epic': 'DESTANSI',
    'legendary': 'EFSANEVİ',
    'firstPack': 'İLK PAKET',
    'open': 'AÇ',
    'gift': 'HEDİYEN',
    'toMenu': 'Ana menüye dön',
    'openGift': 'PAKETİNİ AÇ',
    'improve': 'KALECİNİ GELİŞTİR',
    'upgrade': 'YÜKSELT',
    'equip': 'KALECİNE TAK',
    'level': 'SV',
    'hours': 'SA',
    'ready': 'HAZIRSIN!',
  });

  static const _en = StoryWords._({
    'night': 'A WET NIGHT, LOWER LEAGUES',
    'kick': 'BOOM!',
    'save': 'THUD!',
    'how': 'HOW DID HE\nSAVE THAT?!',
    'nextDay': 'NEXT DAY, IN THE HEADLINES…',
    'paper': 'FOOTBALL POST',
    'newKeeper': 'A WALL IN THE LOWER LEAGUES',
    'keeperName': 'KEEPER NAME',
    'print': 'Print it',
    'newsOut': 'AS THE NEWS SPREADS…',
    'ring': 'RIING!',
    'call': 'BOSS!\n*!\nWE NEED HIM NOW!',
    'clubName': 'CLUB NAME',
    'design': 'Design your crest',
    'agree': 'Club is ready',
    'getHim': 'ALL RIGHT!\nBRING ME\nTHAT KID!',
    'whoIsHe': 'WHO IS HE?',
    'nextMorning': 'THE NEXT MORNING…',
    'ofTheYear': 'WHAT?! THAT IS THE\nTRANSFER OF THE YEAR!',
    'whichClub': 'THAT CLUB',
    'wants': 'WANTS KEEPER *',
    'onTheNews': 'A DAY LATER, ON THE NEWS…',
    'breaking': 'BREAKING',
    'deal': 'IT IS A DEAL!',
    'signHere': 'SIGN HERE',
    'transfer': 'TRANSFER BOMBSHELL',
    'whereToSign': 'WHERE DO\nI SIGN?',
    'contract': 'CONTRACT',
    'keeperPage': 'KEEPER',
    'clubPage': 'CLUB',
    'done': 'Done',
    'forever': 'FINAL ONCE SIGNED',
    'sign': 'Sign',
    'signed': 'SIGNED',
    'click': 'CLICK!',
    'theDay': 'AND THE DAY HAS COME…',
    'firstTime': 'FIRST TIME OUT',
    'teamsOut': 'THE TEAMS WALK OUT…',
    'pick': 'BUILD YOUR SQUAD!',
    'common': 'COMMON',
    'rare': 'RARE',
    'epic': 'EPIC',
    'legendary': 'LEGENDARY',
    'firstPack': 'FIRST PACK',
    'open': 'OPEN',
    'gift': 'YOUR GIFT',
    'toMenu': 'To the menu',
    'openGift': 'OPEN YOUR PACK',
    'improve': 'IMPROVE YOUR KEEPER',
    'upgrade': 'LEVEL UP',
    'equip': 'GIVE IT TO YOUR KEEPER',
    'level': 'LV',
    'hours': 'H',
    'ready': 'YOU ARE READY!',
  });
}
