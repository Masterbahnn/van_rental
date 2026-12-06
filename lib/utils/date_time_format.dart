import 'package:flutter/material.dart';

String formatDateTime(BuildContext context, DateTime? value) {
  if (value == null) return 'Unavailable';

  final localValue = value.toLocal();
  final localizations = MaterialLocalizations.of(context);
  final date = localizations.formatFullDate(localValue);
  final time = localizations.formatTimeOfDay(
    TimeOfDay.fromDateTime(localValue),
  );
  return '$date at $time';
}
