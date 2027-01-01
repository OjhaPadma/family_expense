import 'package:flutter/material.dart';

import 'app_failure.dart';

/// "Delete this …?" with Cancel and Delete. Returns true only for Delete.
Future<bool> confirmDeleteDialog(
  BuildContext context, {
  required String title,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: const Text('You can undo this for a few seconds.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Shows "[deletedText]" with Undo for 5 seconds, then runs [delete] unless the
/// user tapped Undo. The caller hides the row first; [onUndo] brings it back,
/// and so does a failed delete (after a message built from [failureText]).
/// [onDeleted] runs even after the screen is gone, so it must not assume one.
/// If the app closes inside the window, nothing is deleted.
void deleteAfterUndoWindow(
  ScaffoldMessengerState messenger, {
  required String deletedText,
  required String failureText,
  required Future<void> Function() delete,
  required VoidCallback onUndo,
  required VoidCallback onDeleted,
  required bool Function() isMounted,
}) {
  messenger.hideCurrentSnackBar();
  messenger
      .showSnackBar(
        SnackBar(
          content: Text(deletedText),
          duration: const Duration(seconds: 5),
          // A snackbar with an action stays up until dismissed by default;
          // this one must time out so the delete runs.
          persist: false,
          action: SnackBarAction(label: 'Undo', onPressed: () {}),
        ),
      )
      .closed
      .then((reason) async {
        if (reason == SnackBarClosedReason.action) {
          if (isMounted()) onUndo();
          return;
        }
        try {
          await delete();
          onDeleted(); // even if the screen is gone
        } catch (e) {
          if (!isMounted()) return;
          onUndo();
          messenger.showSnackBar(
            SnackBar(
              content: Text(AppFailure.from(e, fallback: failureText).message),
            ),
          );
        }
      });
}
