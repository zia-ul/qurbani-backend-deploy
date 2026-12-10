import 'package:flutter/material.dart';

/// Returns scroll padding that adapts to the device's bottom system inset
/// so the last list/grid item is never clipped behind navigation bars.
EdgeInsets safeScrollPadding(
  BuildContext context, {
  double horizontal = 16,
  double top = 12,
  double extraBottom = 32,
}) {
  return EdgeInsets.fromLTRB(
    horizontal,
    top,
    horizontal,
    MediaQuery.of(context).padding.bottom + extraBottom,
  );
}
