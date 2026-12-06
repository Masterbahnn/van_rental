import 'package:flutter/material.dart';

Future<bool> confirmRentalReturn(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm unit return'),
        content: const Text(
          'Mark this rental as Returned? This action cannot be undone. '
          'The manager and admin will be notified.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm return'),
          ),
        ],
      ),
    ) ??
    false;
