/// Uniform, non-blocking toasts.
///
/// Snackbars clear the previous one, float above the navigation bar, and stay
/// short so they never sit on top of a button the user wants next.
library;

import 'package:flutter/material.dart';

const Duration _toastDuration = Duration(milliseconds: 2600);

void showAppSnack(
  BuildContext context,
  Widget content, {
  SnackBarAction? action,
  Duration duration = _toastDuration,
}) {
  showAppSnackOn(
    ScaffoldMessenger.of(context),
    content,
    action: action,
    duration: duration,
  );
}

void showAppSnackOn(
  ScaffoldMessengerState messenger,
  Widget content, {
  SnackBarAction? action,
  Duration duration = _toastDuration,
}) {
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: content,
        action: action,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
    );
}
