/// Persisted app preferences.
library;

import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  const AppSettings({
    required this.themeMode,
    required this.simSubscriptionId,
    required this.smsThrottleMs,
    required this.autoReceipt,
    required this.useDirectSms,
    required this.templateLanguage,
  });

  final String themeMode; // system | light | dark
  final int simSubscriptionId; // -1 means the default SIM
  final int smsThrottleMs;
  final bool autoReceipt;
  final bool useDirectSms;
  final String templateLanguage; // en | am | ti

  static const AppSettings defaults = AppSettings(
    themeMode: 'system',
    simSubscriptionId: -1,
    smsThrottleMs: 2000,
    autoReceipt: true,
    useDirectSms: true,
    templateLanguage: 'en',
  );

  AppSettings copyWith({
    String? themeMode,
    int? simSubscriptionId,
    int? smsThrottleMs,
    bool? autoReceipt,
    bool? useDirectSms,
    String? templateLanguage,
  }) => AppSettings(
    themeMode: themeMode ?? this.themeMode,
    simSubscriptionId: simSubscriptionId ?? this.simSubscriptionId,
    smsThrottleMs: smsThrottleMs ?? this.smsThrottleMs,
    autoReceipt: autoReceipt ?? this.autoReceipt,
    useDirectSms: useDirectSms ?? this.useDirectSms,
    templateLanguage: templateLanguage ?? this.templateLanguage,
  );
}

class SettingsService {
  const SettingsService._();

  static const String _theme = 'theme_mode';
  static const String _sim = 'sim_subscription_id';
  static const String _throttle = 'sms_throttle_ms';
  static const String _autoReceipt = 'auto_receipt';
  static const String _directSms = 'use_direct_sms';
  static const String _templateLanguage = 'template_language';

  static Future<AppSettings> load() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return AppSettings(
      themeMode: prefs.getString(_theme) ?? AppSettings.defaults.themeMode,
      simSubscriptionId:
          prefs.getInt(_sim) ?? AppSettings.defaults.simSubscriptionId,
      smsThrottleMs:
          prefs.getInt(_throttle) ?? AppSettings.defaults.smsThrottleMs,
      autoReceipt:
          prefs.getBool(_autoReceipt) ?? AppSettings.defaults.autoReceipt,
      useDirectSms:
          prefs.getBool(_directSms) ?? AppSettings.defaults.useDirectSms,
      templateLanguage:
          prefs.getString(_templateLanguage) ??
          AppSettings.defaults.templateLanguage,
    );
  }

  static Future<void> save(AppSettings settings) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_theme, settings.themeMode);
    await prefs.setInt(_sim, settings.simSubscriptionId);
    await prefs.setInt(_throttle, settings.smsThrottleMs);
    await prefs.setBool(_autoReceipt, settings.autoReceipt);
    await prefs.setBool(_directSms, settings.useDirectSms);
    await prefs.setString(_templateLanguage, settings.templateLanguage);
  }
}
