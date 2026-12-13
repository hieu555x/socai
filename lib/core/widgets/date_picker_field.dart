import 'package:flutter/material.dart';

/// Opens the date picker and returns the chosen day (null when dismissed).
///
/// The Material date picker focuses its own header text field
/// (`autofocus: true` in the framework). When the dialog closes, Flutter
/// hands that focus back to the screen and the keyboard pops up inside a
/// field the user never asked for.
///
/// To keep the form calm, the screen's focus scope is cleared before the
/// picker opens and again once it closes: [UnfocusDisposition.scope] drops
/// the scope's focused-child history and focuses the scope itself, so no
/// text field takes the focus and no keyboard appears.
Future<DateTime?> pickDate(
  BuildContext context, {
  required DateTime initialDate,
  DateTime? firstDate,
  DateTime? lastDate,
}) async {
  final scope = FocusScope.of(context, createDependency: false);
  _clearFocus(scope);

  final picked = await showDatePicker(
    context: context,
    initialDate: initialDate,
    firstDate: firstDate ?? DateTime(2020),
    lastDate: lastDate ?? DateTime(2030),
  );

  // The dialog's own scope is disposed a frame after the picker future
  // completes; clearing again catches the focus it hands back.
  _clearFocus(scope);
  WidgetsBinding.instance.addPostFrameCallback((_) => _clearFocus(scope));

  return picked;
}

/// Drops the focus of [scope] without restoring any focused child.
void _clearFocus(FocusScopeNode scope) {
  // A detached node has no context left — it cannot hold the focus and
  // there is nothing to clear.
  if (scope.context == null) return;
  scope.unfocus(disposition: UnfocusDisposition.scope);
}
