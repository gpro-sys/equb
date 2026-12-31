/// App-level localization: English source strings are translated at render
/// time, so new copy stays readable in code while Amharic and Tigrinya users
/// get a fully translated interface.
library;

import 'package:flutter/cupertino.dart' show CupertinoLocalizations;
import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_strings_am.dart';
import 'app_strings_ti.dart';

class AppLocalizations {
  const AppLocalizations(this.locale);

  final Locale locale;

  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('am'),
    Locale('ti'),
  ];

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static AppLocalizations? maybeOf(BuildContext context) =>
      Localizations.of<AppLocalizations>(context, AppLocalizations);

  static AppLocalizations of(BuildContext context) =>
      maybeOf(context) ?? const AppLocalizations(Locale('en'));

  bool get _amharic => locale.languageCode == 'am';
  bool get _tigrinya => locale.languageCode == 'ti';

  /// Memoised translations per language. Dynamic labels are re-rendered on
  /// every theme/language frame, so the regex fallback runs once per unique
  /// string instead of on every build.
  static final Map<String, Map<String, String>> _caches =
      <String, Map<String, String>>{
        'am': <String, String>{},
        'ti': <String, String>{},
      };

  /// Translates one rendered string. Unknown strings (names, numbers, notes)
  /// pass through unchanged.
  String translate(String source) {
    if (source.isEmpty || (!_amharic && !_tigrinya)) return source;
    final Map<String, String> cache = _caches[_amharic ? 'am' : 'ti']!;
    final String? cached = cache[source];
    if (cached != null) return cached;
    final String? direct = (_amharic ? appStringsAm : appStringsTi)[source];
    if (direct != null) return _remember(cache, source, direct);
    for (final (RegExp pattern, String am, String ti) in _rules) {
      final Match? match = pattern.firstMatch(source);
      if (match == null) continue;
      return _remember(cache, source, _fill(_amharic ? am : ti, match));
    }
    return _remember(cache, source, source);
  }

  String _remember(Map<String, String> cache, String source, String value) {
    // Member names and notes are unique, so keep the cache from growing
    // without bound on very large ledgers.
    if (cache.length > 4000) cache.clear();
    cache[source] = value;
    return value;
  }

  String _fill(String template, Match match) {
    return template.replaceAllMapped(RegExp(r'\{(\d+)\}'), (Match m) {
      final int index = int.parse(m.group(1)!);
      // Placeholders are zero-based ({0} is the first capture group).
      final String? value = match.group(index + 1);
      if (value == null) return '';
      // Captures may themselves be known UI labels (e.g. "Daily", "Full share").
      return translate(value);
    });
  }

  /// Dynamic labels assembled in code, matched by shape.
  static final List<(RegExp, String, String)>
  _rules = <(RegExp, String, String)>[
    (RegExp(r'^1 member$'), '1 አባል', '1 ኣባል'),
    (RegExp(r'^(\d+) members?$'), '{0} አባላት', '{0} ኣባላት'),
    (RegExp(r'^1 contact imported\.$'), '1 አባል ተጨምሯል።', '1 ኣባል ተወሲኹ።'),
    (
      RegExp(r'^(\d+) contacts? imported\.$'),
      '{0} አባሎች ተጨመሩ።',
      '{0} ኣባላት ተወሲኾም።',
    ),
    (
      RegExp(
        r'^(\d+) imported · (\d+) skipped \(already saved or invalid\)\.$',
      ),
      '{0} ተጨመሩ · {1} ተዘለሉ (አስቀድሞ ተቀምጠዋል ወይም ትክክል አይደሉም)።',
      '{0} ተኣቲዮም · {1} ተዘሊሎም (ቀዲሞም ተዓቂቦም ወይ ቅኑዓት ኣይኮኑን)።',
    ),
    (RegExp(r'^(\d+) archived$'), '{0} በማህደር', '{0} ተቐሚጦም'),
    (RegExp(r'^(\d+) Equb$'), '{0} እቁብ', '{0} ዕቁብ'),
    (RegExp(r'^(\d+) Equbs$'), '{0} እቁቦች', '{0} ዕቁባት'),
    (RegExp(r'^(\d+) total$'), 'ጠቅላላ {0}', 'ጠቕላላ {0}'),
    (RegExp(r'^(\d+) unpaid$'), '{0} ያልተከፈለ', '{0} ዘይተኸፍለ'),
    (RegExp(r'^(\d+) active$'), '{0} ንቁ', '{0} ንጡፍ'),
    (
      RegExp(r'^(\d+) members? · (.+) shares?$'),
      '{0} አባላት · {1} ድርሻ',
      '{0} ኣባላት · {1} ድርሻ',
    ),
    (RegExp(r'^(\d+) shares?$'), '{0} ድርሻ', '{0} ድርሻ'),
    (RegExp(r'^([0-9][0-9.,]*) shares?$'), '{0} ድርሻ', '{0} ድርሻ'),
    (RegExp(r'^(\d+) cycles? complete$'), '{0} ዙር ተጠናቅቋል', '{0} ዙር ተወዲኡ'),
    (RegExp(r'^(\d+) of (\d+) paid$'), 'ከ{1} ውስጥ {0} ተከፍሏል', 'ካብ {1} {0} ተኸፊሉ'),
    (
      RegExp(r'^(\d+) of (\d+) members? paid$'),
      'ከ{1} አባላት {0} ከፍለዋል',
      'ካብ {1} ኣባላት {0} ከፊሎም',
    ),
    (RegExp(r'^1 member paid$'), '1 አባል ከፍሏል', '1 ኣባል ከፊሉ'),
    (RegExp(r'^(\d+) members? paid$'), '{0} አባላት ከፍለዋል', '{0} ኣባላት ከፊሎም'),
    (
      RegExp(r'^(\d+)% collected across (\d+) active Equbs?$'),
      'ከ{1} ንቁ እቁቦች {0}% ተሰብስቧል',
      'ካብ {1} ንጡፋት ዕቁባት {0}% ተኣኪቡ',
    ),
    (RegExp(r'^(.+) paid out$'), '{0} ተከፍሏል', '{0} ተኸፊሉ'),
    (
      RegExp(r'^(.+) of (.+) collected$'),
      'ከ{1} ውስጥ {0} ተሰብስቧል',
      'ካብ {1} {0} ተኣኪቡ',
    ),
    (RegExp(r'^(.+) per cycle\.$'), 'በየዙሩ {0}', 'ኣብ ነፍሲ ወከፍ ዙር {0}'),
    (
      RegExp(
        r'^Each full share pays (.+) per cycle\. Half shares pay half that amount\.$',
      ),
      'እያንዳንዱ ሙሉ ድርሻ በየዙሩ {0} ይከፍላል። ግማሽ ድርሻ የዚህን ግማሽ ይከፍላል።',
      'ነፍሲ ወከፍ ምሉእ ድርሻ ኣብ ነፍሲ ወከፍ ዙር {0} ይኸፍል። ፍርቂ ድርሻ ፍርቂ እቲ መጠን ይኸፍል።',
    ),
    (RegExp(r'^Cycle (\d+)/(\d+)$'), 'ዙር {0}/{1}', 'ዙር {0}/{1}'),
    (RegExp(r'^Cycle (\d+) of (\d+)$'), 'ዙር {0} ከ{1}', 'ዙር {0} ካብ {1}'),
    (RegExp(r'^Cycle (\d+)$'), 'ዙር {0}', 'ዙር {0}'),
    (
      RegExp(r'^Cycle (\d+) · due (.+)$'),
      'ዙር {0} · የሚከፈልበት {1}',
      'ዙር {0} · ዝኽፈለሉ {1}',
    ),
    (
      RegExp(r'^Cycle (\d+) · (\d+) unpaid$'),
      'ዙር {0} · {1} ያልተከፈለ',
      'ዙር {0} · {1} ዘይተኸፍለ',
    ),
    (
      RegExp(r'^Cycle (\d+) · manual draw$'),
      'ዙር {0} · በእጅ ዕጣ',
      'ዙር {0} · ብኢድ ዕጫ',
    ),
    (RegExp(r'^Cycle (\d+) · random draw$'), 'ዙር {0} · በዕጣ', 'ዙር {0} · ብዕጫ'),
    (
      RegExp(r'^Cycle (\d+): (.+) won (.+)\.$'),
      'ዙር {0}፡ {1} {2} አሸንፏል።',
      'ዙር {0}፡ {1} {2} ተዓዊቱ።',
    ),
    (RegExp(r'^Due (.+)$'), 'የሚከፈልበት {0}', 'ዝኽፈለሉ {0}'),
    (
      RegExp(r'^(Daily|Weekly|Monthly) · due (.+)$'),
      '{0} · የሚከፈልበት {1}',
      '{0} · ዝኽፈለሉ {1}',
    ),
    (
      RegExp(r'^(Daily|Weekly|Monthly) · finished$'),
      '{0} · ተጠናቅቋል',
      '{0} · ተወዲኡ',
    ),
    (
      RegExp(r'^(Daily|Weekly|Monthly) · started (.+)$'),
      '{0} · የጀመረው {1}',
      '{0} · ዝጀመረ {1}',
    ),
    (
      RegExp(r'^Pot (.+) · (\d+) tickets? in the draw$'),
      'ገንዘብ {0} · በዕጣው {1} ዕጣ',
      'ገንዘብ {0} · ኣብቲ ዕጫ {1} ዕጫ',
    ),
    (RegExp(r'^Half share with (.+)$'), 'ግማሽ ድርሻ ከ{0} ጋር', 'ፍርቂ ድርሻ ምስ {0}'),
    (RegExp(r'^Paired with (.+)$'), 'ከ{0} ጋር ተጣምሯል', 'ምስ {0} ተጣሚሩ'),
    (
      RegExp(r'^Remind (\d+) unpaid$'),
      '{0} ያልተከፈሉትን አስታውስ',
      '{0} ዘይተኸፍሉ ኣዘኻኽር',
    ),
    (RegExp(r'^Remind (\d+)$'), '{0} አስታውስ', '{0} ኣዘኻኽር'),
    (RegExp(r'^Show archived \((\d+)\)$'), 'በማህደር ({0})', 'ተቐሚጦም ({0})'),
    (RegExp(r'^Import (\d+) contacts?$'), '{0} አባሎችን አስገባ', '{0} ኣባላት ኣእቱ'),
    (RegExp(r'^Send (\d+) SMS\?$'), '{0} SMS ይላኩ?', '{0} SMS ይለኣኹ?'),
    (RegExp(r'^Send all \((\d+)\)$'), 'ሁሉንም ላክ ({0})', 'ኩሎም ስደድ ({0})'),
    (
      RegExp(r'^To (\d+) members · (.+) first$'),
      'ለ{0} አባላት · መጀመሪያ {1}',
      'ን{0} ኣባላት · ቀዳማይ {1}',
    ),
    (RegExp(r'^To (.+) · (.+)$'), 'ለ{0} · {1}', 'ን{0} · {1}'),
    (RegExp(r'^(.+) · cycle (\d+)$'), '{0} · ዙር {1}', '{0} · ዙር {1}'),
    (RegExp(r'^(\d+) (?:done|processed)$'), '{0} ተከናውኗል', '{0} ተሰሪሑ'),
    (
      RegExp(r'^(\d+) of (\d+) processed$'),
      '{0} ከ{1} ተከናውኗል',
      '{0} ካብ {1} ተሰሪሑ',
    ),
    (RegExp(r'^(\d+) failed$'), '{0} አልተሳካም', '{0} ኣይተዓወተን'),
    (
      RegExp(r'^Retry all failed \((\d+)\)$'),
      'ያልተላኩትን ሁሉንም እንደገና ላክ ({0})',
      'ዘይተላእኩ ኩሎም ደጊምካ ስደድ ({0})',
    ),
    (
      RegExp(r'^Retry failed \((\d+)\)$'),
      'ያልተላኩትን እንደገና ላክ ({0})',
      'ዘይተላእኩ ደጊምካ ስደድ ({0})',
    ),
    (
      RegExp(r'^SMS app opened for (.+)\.$'),
      'የSMS መተግበሪያ ለ{0} ተከፍቷል።',
      'ኣፕ SMS ን{0} ተኸፊቱ።',
    ),
    (
      RegExp(r'^(\d+) SMS messages? queued\.$'),
      '{0} SMS ተሰልፏል።',
      '{0} SMS ተሰሊፉ።',
    ),
    (
      RegExp(r'^(\d+) sent, (\d+) failed \(stopped\)\.$'),
      '{0} ተልኳል፣ {1} አልተሳካም (ቆሟል)።',
      '{0} ተላኢኹ፣ {1} ኣይተዓወተን (ጠጠው ኢሉ)።',
    ),
    (
      RegExp(r'^(\d+) sent, (\d+) failed\.$'),
      '{0} ተልኳል፣ {1} አልተሳካም።',
      '{0} ተላኢኹ፣ {1} ኣይተዓወተን።',
    ),
    (
      RegExp(r'^(\d+) characters · long messages use multiple SMS parts$'),
      '{0} ፊደሎች · ረጅም መልዕክቶች ብዙ የSMS ክፍሎችን ይጠቀማሉ',
      '{0} ፊደላት · ነዊሕ መልእኽትታት ብዙሓት ክፍልታት SMS ይጠቕሙ',
    ),
    (
      RegExp(
        r'^(\d+) messages are ready\. Turn on direct SMS in Settings to send them all through your SIM, or open the first one in your SMS app\.$',
      ),
      '{0} መልዕክቶች ዝግጁ ናቸው። ሁሉንም በSIM ካርድዎ ለመላክ በቅንብሮች ውስጥ ቀጥታ SMS ያብሩ፣ ወይም የመጀመሪያውን በSMS መተግበሪያዎ ይክፈቱ።',
      '{0} መልእኽትታት ዝተዳለዉ እዮም። ኩሎም ብSIMካ ንምስዳድ ኣብ ቅጥዕታት ቀጥታ SMS ወልዕ፣ ወይ ነቲ ቀዳማይ ኣብ ኣፕ SMSካ ክፈት።',
    ),
    (
      RegExp(r'^Backup restored · (\d+) Equbs?, (\d+) members?\.$'),
      'መጠባበቂያ ተመልሷል · {0} እቁቦች፣ {1} አባላት።',
      'መሐለዊ ቅዳሕ ተመሊሱ · {0} ዕቁባት፣ {1} ኣባላት።',
    ),
    (RegExp(r'^Saved as (.+)$'), 'ተቀምጧል፡ {0}', 'ተዓቂቡ፡ {0}'),
    (
      RegExp(r'^This phone number already belongs to (.+)\.$'),
      'ይህ የስልክ ቁጥር አስቀድሞ የ{0} ነው።',
      'እዚ ቁፅሪ ስልኪ ቀዲሙ ናይ {0} እዩ።',
    ),
    (RegExp(r'^Archive (.+)\?$'), '{0} በማህደር ይቀመጥ?', '{0} ይቐመጥ?'),
    (RegExp(r'^Delete (.+)\?$'), '{0} ይጥፋ?', '{0} ይጥፋእ?'),
    (RegExp(r'^“(.+)” will be removed\.$'), '“{0}” ይሰረዛል።', '“{0}” ክእለ እዩ።'),
    (
      RegExp(r'^Pays (.+) per cycle\.$'),
      'በየዙሩ {0} ይከፍላል።',
      'ኣብ ነፍሲ ወከፍ ዙር {0} ይኸፍል።',
    ),
    (
      RegExp(
        r'^Sent through your SIM card with (.+)s between messages\. Carrier charges may apply\.$',
      ),
      'በSIM ካርድዎ ተልኳል፤ በመልዕክቶች መካከል {0} ሰከንድ። የአገልግሎት ክፍያ ሊኖር ይችላል።',
      'ብSIMካ ተላኢኹ፤ ኣብ መንጎ መልእኽትታት {0} ሰከንድ። ክፍሊት ኣገልግሎት ክህሉ ይኽእል።',
    ),
    (
      RegExp(r'^Could not export backup: (.+)$'),
      'መጠባበቂያ ማውጣት አልተቻለም፡ {0}',
      'መሐለዊ ቅዳሕ ምውፃእ ኣይተኻእለን፡ {0}',
    ),
    (
      RegExp(r'^Could not restore backup: (.+)$'),
      'መጠባበቂያ መመለስ አልተቻለም፡ {0}',
      'መሐለዊ ቅዳሕ ምምላስ ኣይተኻእለን፡ {0}',
    ),
    (
      RegExp(r'^Could not export statement: (.+)$'),
      'ሪፖርት ማውጣት አልተቻለም፡ {0}',
      'ሪፖርት ምውፃእ ኣይተኻእለን፡ {0}',
    ),
    (RegExp(r'^Broadcast to (.+)$'), 'ለ{0} ላክ', 'ናብ {0} ስደድ'),
    (
      RegExp(r'^The same message goes to (\d+) members\.$'),
      'ተመሳሳይ መልዕክት ወደ {0} አባላት ይላካል።',
      'ተመሳሳይ መልእኽቲ ናብ {0} ኣባላት ይልኣኽ።',
    ),
    (RegExp(r'^Share (.+)$'), 'ድርሻ {0}', 'ድርሻ {0}'),
    (
      RegExp(r'^(\d+) cycles? paid · (.+)$'),
      '{0} ዙር ተከፍሏል · {1}',
      '{0} ዙር ተኸፊሉ · {1}',
    ),
    (
      RegExp(r'^(\d+) of (\d+) members? (?:has|have) paid$'),
      '{0} ከ{1} አባላት ከፍለዋል',
      '{0} ካብ {1} ኣባላት ከፊሎም',
    ),
    (
      RegExp(r'^(\d+) payments? recorded for cycle (\d+)\.$'),
      '{0} ክፍያ ለዙር {1} ተመዝግቧል።',
      '{0} ክፍሊት ንዙር {1} ተመዝጊቡ።',
    ),
    (RegExp(r'^(.+) payout · manual$'), '{0} ክፍያ · በእጅ', '{0} ክፍሊት · ብኢድ'),
    (RegExp(r'^(.+) payout · random$'), '{0} ክፍያ · በዕጣ', '{0} ክፍሊት · ብዕጫ'),
    (RegExp(r'^of (.+) pot$'), 'ከ{0} ገንዘብ', 'ካብ {0} ገንዘብ'),
    (RegExp(r'^(.+) · ([0-9][0-9,.]* ETB)$'), '{0} · {1}', '{0} · {1}'),
    (
      RegExp(
        r'^Confirm that (.+) was handed over to (.+)\. This settles the payout for cycle (\d+)\.$',
      ),
      'የ{0} ክፍያ ለ{1} መሰጠቱን ያረጋግጡ። ይህ የዙር {2} ክፍያን ያጠናቅቃል።',
      'ክፍሊት {0} ን{1} ምውሃቡ ኣረጋግፅ። እዚ ነቲ ናይ ዙር {2} ክፍሊት ይዛዝሞ።',
    ),
    (
      RegExp(r'^The spot keeps its (.+) and any payments already recorded\.$'),
      'ቦታው {0} እና አስቀድመው የተመዘገቡ ክፍያዎችን ይይዛል።',
      'ቦታኡ {0}ን ቅድሚ ሕጂ ዝተመዝገቡ ክፍሊታትን ይሕዝ።',
    ),
    (
      RegExp(r'^Dates appear as (.+)\.$'),
      'ቀኖች እንደ {0} ይታያሉ።',
      'መዓልታት ከም {0} ይርኣዩ።',
    ),
    (
      RegExp(r'^(.+) new shares · (\d+) cycles in total$'),
      '{0} አዲስ ድርሻ · በአጠቃላይ {1} ዙር',
      '{0} ሓድሽ ድርሻ · ብጠቕላላ {1} ዙር',
    ),
    (RegExp(r'^Remove (.+)\?$'), '{0} ይወገድ?', '{0} ይወገድ?'),
    (RegExp(r'^Replace (.+)$'), '{0} ተካ', '{0} ተክእ'),
    (RegExp(r'^(\d+) selected$'), '{0} ተመርጧል', '{0} ተመሪፁ'),
    (
      RegExp(r'^Backup table "(.+)" is malformed\.$'),
      'የመጠባበቂያ ሰንጠረዥ "{0}" ተበላሽቷል።',
      'ሰደቓ መሐለዊ ቅዳሕ "{0}" ተበላሽዩ።',
    ),
    (
      RegExp(r'^Backup table "(.+)" has a bad row\.$'),
      'የመጠባበቂያ ሰንጠረዥ "{0}" የተበላሸ ረድፍ አለው።',
      'ሰደቓ መሐለዊ ቅዳሕ "{0}" ዘይቅኑዕ ረድፊ ኣለዎ።',
    ),
    (
      RegExp(
        r'^All members must pay before the draw\. (\d+) member is still unpaid\.$',
      ),
      'ሁሉም አባላት ከዕጣ በፊት መክፈል አለባቸው። {0} አባል ገና አልከፈለም።',
      'ኩሎም ኣባላት ቅድሚ ዕጫ ክኸፍሉ ኣለዎም። {0} ኣባል ገና ኣይከፈለን።',
    ),
    (
      RegExp(
        r'^All members must pay before the draw\. (\d+) members are still unpaid\.$',
      ),
      'ሁሉም አባላት ከዕጣ በፊት መክፈል አለባቸው። {0} አባላት ገና አልከፈሉም።',
      'ኩሎም ኣባላት ቅድሚ ዕጫ ክኸፍሉ ኣለዎም። {0} ኣባላት ገና ኣይከፈሉን።',
    ),
    (RegExp(r'^([0-9][0-9,.]*) ETB$'), '{0} ብር', '{0} ብር'),
    (RegExp(r'^Day (\d+)$'), 'ቀን {0}', 'መዓልቲ {0}'),
  ];
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      const <String>{'en', 'am', 'ti'}.contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture<AppLocalizations>(AppLocalizations(locale));

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

Locale _materialLocale(Locale locale) =>
    locale.languageCode == 'ti' ? const Locale('am') : locale;

class FallbackMaterialLocalizations
    extends LocalizationsDelegate<MaterialLocalizations> {
  const FallbackMaterialLocalizations();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      GlobalMaterialLocalizations.delegate.load(_materialLocale(locale));

  @override
  bool shouldReload(FallbackMaterialLocalizations old) => false;
}

class FallbackWidgetsLocalizations
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const FallbackWidgetsLocalizations();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      GlobalWidgetsLocalizations.delegate.load(_materialLocale(locale));

  @override
  bool shouldReload(FallbackWidgetsLocalizations old) => false;
}

class FallbackCupertinoLocalizations
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const FallbackCupertinoLocalizations();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      GlobalCupertinoLocalizations.delegate.load(_materialLocale(locale));

  @override
  bool shouldReload(FallbackCupertinoLocalizations old) => false;
}

extension AppLocalizationsContext on BuildContext {
  String tr(String source) => AppLocalizations.of(this).translate(source);
}
