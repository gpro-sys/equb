/// A single-line button caption that shrinks instead of wrapping.
library;

import 'package:flutter/material.dart';

import '../l10n/localized_text.dart';

/// Button text stays on one line at every text scale.
///
/// Translated labels can be longer than their English source; inside a
/// half-width button they would otherwise wrap and grow the button. The
/// label shrinks a little when space runs out, so rows keep a constant
/// height.
class ButtonLabel extends StatelessWidget {
  const ButtonLabel(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: LocalizedText(text, maxLines: 1, softWrap: false, style: style),
    );
  }
}
