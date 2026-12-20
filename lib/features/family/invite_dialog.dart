import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shows the family's invite code with a button that copies it. Anyone with the
/// code can join the family, so it is only shown to members.
Future<void> showInviteDialog(BuildContext context, {required String code}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Invite someone'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Share this code. Anyone who has it can join your family and see its expenses.',
          ),
          const SizedBox(height: 16),
          Center(
            child: SelectableText(
              code,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Close'),
        ),
        FilledButton.icon(
          icon: const Icon(Icons.copy),
          label: const Text('Copy code'),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: code));
            if (dialogContext.mounted) {
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Invite code copied')),
              );
            }
          },
        ),
      ],
    ),
  );
}
