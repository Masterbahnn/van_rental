import 'package:flutter/material.dart';

class AppErrorCodes {
  static const sessionRestore = 'VRS-AUTH-001';
  static const accountLookup = 'VRS-AUTH-002';
  static const loginSession = 'VRS-AUTH-003';
  static const accountCreate = 'VRS-AUTH-004';
  static const signupAccountLoad = 'VRS-AUTH-005';
  static const signupSession = 'VRS-AUTH-006';
  static const signOut = 'VRS-AUTH-007';
  static const invalidCredentials = 'VRS-AUTH-008';

  static const themePreference = 'VRS-SET-001';
  static const themeLoad = 'VRS-SET-002';
  static const accountUpdate = 'VRS-ACCOUNT-001';
  static const accountRoleUpdate = 'VRS-ACCOUNT-002';
  static const accountLoad = 'VRS-ACCOUNT-003';

  static const destinationLoad = 'VRS-DEST-001';
  static const destinationSave = 'VRS-DEST-002';
  static const destinationDelete = 'VRS-DEST-003';

  static const unitLoad = 'VRS-UNIT-001';
  static const unitRefresh = 'VRS-UNIT-002';
  static const unitSave = 'VRS-UNIT-003';
  static const unitDelete = 'VRS-UNIT-004';
  static const unitImageSelect = 'VRS-UNIT-005';
  static const unitImageCleanup = 'VRS-UNIT-006';

  static const requestLoad = 'VRS-RENT-001';
  static const requestSubmit = 'VRS-RENT-002';
  static const requestDecision = 'VRS-RENT-003';
  static const rentLoad = 'VRS-RENT-004';
  static const rentStatusUpdate = 'VRS-RENT-005';

  static const driverLoad = 'VRS-DRIVER-001';
  static const feedbackLoad = 'VRS-FEEDBACK-001';
  static const feedbackSubmit = 'VRS-FEEDBACK-002';

  static const notification = 'VRS-NOTIFY-001';
  static const notificationRecipients = 'VRS-NOTIFY-002';
}

String formatAppError({
  required String code,
  required String message,
  Object? error,
}) {
  final formatted = '[$code] $message';
  if (error == null) return formatted;

  final details = _sanitizeDiagnostic(error);
  return '$formatted\nDetails: $details';
}

class AppErrorMessage extends StatelessWidget {
  final String message;
  final TextStyle? style;

  const AppErrorMessage(this.message, {this.style, super.key});

  @override
  Widget build(BuildContext context) {
    const detailsMarker = '\nDetails: ';
    final detailsStart = message.indexOf(detailsMarker);
    if (detailsStart < 0) return Text(message, style: style);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message.substring(0, detailsStart), style: style),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 8),
          title: const Text('Show details'),
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SelectableText(
                message.substring(detailsStart + detailsMarker.length),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

String _sanitizeDiagnostic(Object error) {
  var details = error.toString().trim();
  details = details.replaceAllMapped(
    RegExp(
      r'''((?:password|passwd|secret|token|api[_-]?key|notification[_-]?key|authorization|private[_-]?key)\s*[=:]\s*)(?:"[^"]*"|'[^']*'|[^\s,;]+)''',
      caseSensitive: false,
    ),
    (match) => '${match.group(1)}[redacted]',
  );
  details = details.replaceAll(
    RegExp(r'Bearer\s+[A-Za-z0-9._~+/-]+=*', caseSensitive: false),
    'Bearer [redacted]',
  );
  details = details.replaceAll(
    RegExp(r'\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b', caseSensitive: false),
    '[email redacted]',
  );
  details = details.replaceAll(
    RegExp(r'\b\w+://[^:/@\s]+:[^@\s]+@', caseSensitive: false),
    '[credentials redacted]@',
  );
  if (details.isEmpty) details = error.runtimeType.toString();
  if (details.length > 400) {
    details = '${details.substring(0, 397)}...';
  }
  return details;
}
