/// Persisted app preferences.
library;

import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  const AppSettings({
    required this.themeMode,
    required this.simSubscriptionId,
    required this.smsThrottleMs,
    required this.autoReceipt,
    required this.autoMarkPayout,
    required this.useDirectSms,
    required this.calendar,
    required this.appLanguage,
    required this.permissionsRequested,
  });

  final String themeMode; // system | light | dark
  final int simSubscriptionId; // -1 means the default SIM
  final int smsThrottleMs;
  final bool autoReceipt;

  /// When true a drawn payout is settled immediately. Off by default so the
  /// organiser confirms the hand-over manually.
  final bool autoMarkPayout;
  final bool useDirectSms;
  final String calendar; // ethiopian | gregorian
  final String appLanguage; // en | am | ti
  final bool permissionsRequested;

  static const AppSettings defaults = AppSettings(
    themeMode: 'system',
    simSubscriptionId: -1,
    smsThrottleMs: 2000,
    autoReceipt: false,
    autoMarkPayout: false,
    useDirectSms: true,
    calendar: 'ethiopian',
    appLanguage: 'en',
    permissionsRequested: false,
  );

  AppSettings copyWith({
    String? themeMode,
    int? simSubscriptionId,
    int? smsThrottleMs,
    bool? autoReceipt,
    bool? autoMarkPayout,
    bool? useDirectSms,
    String? calendar,
    String? appLanguage,
    bool? permissionsRequested,
  }) => AppSettings(
    themeMode: themeMode ?? this.themeMode,
    simSubscriptionId: simSubscriptionId ?? this.simSubscriptionId,
    smsThrottleMs: smsThrottleMs ?? this.smsThrottleMs,
    autoReceipt: autoReceipt ?? this.autoReceipt,
    autoMarkPayout: autoMarkPayout ?? this.autoMarkPayout,
    useDirectSms: useDirectSms ?? this.useDirectSms,
    calendar: calendar ?? this.calendar,
    appLanguage: appLanguage ?? this.appLanguage,
    permissionsRequested: permissionsRequested ?? this.permissionsRequested,
  );
}

class SettingsService {
  const SettingsService._();

  static const String _theme = 'theme_mode';
  static const String _sim = 'sim_subscription_id';
  static const String _throttle = 'sms_throttle_ms';
  static const String _autoReceipt = 'auto_receipt';
  static const String _autoMarkPayout = 'auto_mark_payout';
  static const String _directSms = 'use_direct_sms';
  static const String _calendar = 'calendar_system';
  static const String _appLanguage = 'app_language';
  static const String _permissionsRequested = 'permissions_requested';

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
      autoMarkPayout:
          prefs.getBool(_autoMarkPayout) ?? AppSettings.defaults.autoMarkPayout,
      useDirectSms:
          prefs.getBool(_directSms) ?? AppSettings.defaults.useDirectSms,
      calendar: prefs.getString(_calendar) ?? AppSettings.defaults.calendar,
      appLanguage:
          prefs.getString(_appLanguage) ?? AppSettings.defaults.appLanguage,
      permissionsRequested:
          prefs.getBool(_permissionsRequested) ??
          AppSettings.defaults.permissionsRequested,
    );
  }

  static Future<void> save(AppSettings settings) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_theme, settings.themeMode);
    await prefs.setInt(_sim, settings.simSubscriptionId);
    await prefs.setInt(_throttle, settings.smsThrottleMs);
    await prefs.setBool(_autoReceipt, settings.autoReceipt);
    await prefs.setBool(_autoMarkPayout, settings.autoMarkPayout);
    await prefs.setBool(_directSms, settings.useDirectSms);
    await prefs.setString(_calendar, settings.calendar);
    await prefs.setString(_appLanguage, settings.appLanguage);
    await prefs.setBool(_permissionsRequested, settings.permissionsRequested);
  }
}
