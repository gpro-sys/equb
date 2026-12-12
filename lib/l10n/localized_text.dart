/// A [Text] replacement that renders the current language.
///
/// It extends [Text] so `find.text()` and all normal layout/semantics
/// behaviour keep working, while the visible string is translated from its
/// English source at build time.
library;

import 'package:flutter/material.dart';

import 'app_localizations.dart';

class LocalizedText extends Text {
  const LocalizedText(
    super.data, {
    super.key,
    super.style,
    super.strutStyle,
    super.textAlign,
    super.textDirection,
    super.locale,
    super.softWrap,
    super.overflow,
    super.textScaler,
    super.maxLines,
    super.semanticsLabel,
    super.semanticsIdentifier,
    super.textWidthBasis,
    super.textHeightBehavior,
    super.selectionColor,
  });

  @override
  Widget build(BuildContext context) {
    final String source = data ?? '';
    final String translated =
        AppLocalizations.maybeOf(context)?.translate(source) ?? source;
    // Render the translated string through Text's own layout path. Calling
    // `build` on a throwaway Text keeps one widget in the tree (this one), so
    // widget tests that match the English source text stay unambiguous.
    return Text(
      translated,
      style: style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      locale: locale,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel,
      semanticsIdentifier: semanticsIdentifier,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      selectionColor: selectionColor,
    ).build(context);
  }
}
