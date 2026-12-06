import 'dart:convert';

import 'package:http/http.dart' as http;

import '../database/database.dart';

class NotificationSendException implements Exception {
  final String message;

  const NotificationSendException(this.message);

  @override
  String toString() => message;
}

Future<void> sendEmailNotification({
  required String recipient,
  required String subject,
  required String body,
}) async {
  final uri = _apiUri('/api/notifications');
  final headers = <String, String>{'Content-Type': 'application/json'};
  final token = DatabaseApi.accessToken;
  if (token != null && token.isNotEmpty) {
    headers['Authorization'] = 'Bearer $token';
  }
  final response = await http.post(
    uri,
    headers: headers,
    body: jsonEncode({
      'recipient': recipient,
      'subject': subject,
      'body': body,
    }),
  );

  if (response.statusCode >= 200 && response.statusCode < 300) {
    return;
  }

  throw NotificationSendException(
    _responseError(response, 'Unable to send email notification.'),
  );
}

Future<void> sendRentRequestNotification({
  required List<String> recipients,
  required String requesterEmail,
  required String subject,
  required String body,
}) async {
  final uri = _apiUri('/api/rent-request-notifications');
  final headers = <String, String>{'Content-Type': 'application/json'};
  final token = DatabaseApi.accessToken;
  if (token != null && token.isNotEmpty) {
    headers['Authorization'] = 'Bearer $token';
  }
  final response = await http.post(
    uri,
    headers: headers,
    body: jsonEncode({
      'recipients': recipients,
      'requesterEmail': requesterEmail,
      'subject': subject,
      'body': body,
    }),
  );

  if (response.statusCode >= 200 && response.statusCode < 300) {
    return;
  }

  throw NotificationSendException(
    _responseError(response, 'Unable to send rental request notification.'),
  );
}

Uri _apiUri(String path) {
  final base = DatabaseApi.baseUrl.endsWith('/')
      ? DatabaseApi.baseUrl.substring(0, DatabaseApi.baseUrl.length - 1)
      : DatabaseApi.baseUrl;
  return Uri.parse('$base$path');
}

String _responseError(http.Response response, String fallback) {
  dynamic payload;
  try {
    payload = jsonDecode(response.body);
  } on FormatException catch (error) {
    return '$fallback (HTTP ${response.statusCode}; invalid error response: ${error.message})';
  }
  if (payload is Map<String, dynamic> && payload['error'] is String) {
    final message = payload['error'] as String;
    final diagnostic = payload['diagnostic'];
    if (diagnostic is String) return '$message ($diagnostic)';
    return message;
  }
  return '$fallback (HTTP ${response.statusCode}).';
}
