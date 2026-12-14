/// Thin wrapper around the Android MethodChannel (`equb/native`).
library;

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';

class NativeFailure implements Exception {
  const NativeFailure(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

class NativeBridge {
  NativeBridge({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('equb/native');

  final MethodChannel _channel;

  static const String _channelName = 'equb/native';

  bool get isAndroid => !kIsWeb && Platform.isAndroid;

  Future<bool> hasSmsPermission() async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('hasSmsPermission') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> requestSmsPermission() async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('requestSmsPermission') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<List<SimCard>> listSims() async {
    if (!isAndroid) return const <SimCard>[];
    try {
      final List<Map<Object?, Object?>>? data = await _channel
          .invokeListMethod<Map<Object?, Object?>>('listSims');
      return <SimCard>[
        for (final Map<Object?, Object?> row in data ?? const [])
          SimCard.fromMap(row),
      ];
    } on MissingPluginException {
      return const <SimCard>[];
    } on PlatformException {
      return const <SimCard>[];
    }
  }

  Future<void> sendSms({
    required String address,
    required String body,
    int subscriptionId = -1,
  }) async {
    if (!isAndroid) {
      throw const NativeFailure(
        'unsupported',
        'SMS is only available on Android.',
      );
    }
    try {
      await _channel.invokeMethod<bool>('sendSms', <String, Object?>{
        'address': address,
        'body': body,
        'subscriptionId': subscriptionId,
      });
    } on MissingPluginException {
      throw const NativeFailure(
        'unsupported',
        'SMS is only available on Android.',
      );
    } on PlatformException catch (error) {
      throw NativeFailure(
        error.code,
        error.message ?? 'SMS could not be sent.',
      );
    }
  }

  Future<void> composeSms({
    required String address,
    required String body,
  }) async {
    if (!isAndroid) {
      throw const NativeFailure(
        'unsupported',
        'The SMS composer is only available on Android.',
      );
    }
    try {
      await _channel.invokeMethod<bool>('composeSms', <String, Object?>{
        'address': address,
        'body': body,
      });
    } on MissingPluginException {
      throw const NativeFailure(
        'unsupported',
        'The SMS composer is only available on Android.',
      );
    } on PlatformException catch (error) {
      throw NativeFailure(
        error.code,
        error.message ?? 'No SMS app could be opened.',
      );
    }
  }

  Future<bool> hasContactsPermission() async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('hasContactsPermission') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> requestContactsPermission() async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('requestContactsPermission') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Asks Android for the SMS, phone-state, contacts and notification
  /// permissions the app can use. Returns whether SMS sending was granted.
  Future<bool> requestInitialPermissions() async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('requestInitialPermissions') ??
          false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<List<ContactRecord>> listContacts() async {
    if (!isAndroid) return const <ContactRecord>[];
    try {
      final List<Map<Object?, Object?>>? rows = await _channel
          .invokeListMethod<Map<Object?, Object?>>('listContacts');
      return <ContactRecord>[
        for (final Map<Object?, Object?> row in rows ?? const [])
          ContactRecord.fromMap(row),
      ];
    } on MissingPluginException {
      throw const NativeFailure(
        'unsupported',
        'Contacts are only available on Android.',
      );
    } on PlatformException catch (error) {
      throw NativeFailure(
        error.code,
        error.message ?? 'Contacts could not be read.',
      );
    }
  }

  /// Opens the system save dialog. Returns the written URI, or null if
  /// cancelled. Returns null on non-Android platforms.
  Future<String?> exportTextFile({
    required String fileName,
    required String mimeType,
    required String content,
  }) async {
    if (!isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>(
        'exportTextFile',
        <String, Object?>{
          'fileName': fileName,
          'mimeType': mimeType,
          'content': content,
        },
      );
    } on MissingPluginException {
      return null;
    } on PlatformException catch (error) {
      throw NativeFailure(
        error.code,
        error.message ?? 'The file could not be saved.',
      );
    }
  }

  /// Opens the system open dialog and returns file text, or null if cancelled.
  Future<String?> importTextFile({String mimeType = 'application/json'}) async {
    if (!isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>(
        'importTextFile',
        <String, Object?>{'mimeType': mimeType},
      );
    } on MissingPluginException {
      return null;
    } on PlatformException catch (error) {
      throw NativeFailure(
        error.code,
        error.message ?? 'The file could not be read.',
      );
    }
  }

  @override
  String toString() => 'NativeBridge($_channelName)';
}
