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
  bool persist = false,
}) {
  showAppSnackOn(
    ScaffoldMessenger.of(context),
    content,
    action: action,
    duration: duration,
    persist: persist,
  );
}

void showAppSnackOn(
  ScaffoldMessengerState messenger,
  Widget content, {
  SnackBarAction? action,
  Duration duration = _toastDuration,
  bool persist = false,
}) {
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: content,
        action: action,
        // Flutter defaults [SnackBar.persist] to true whenever an action is
        // present, which leaves the toast on screen until it is swiped away.
        // Keep every snackbar self-dismissing unless a caller opts in.
        persist: persist,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
    );
}
