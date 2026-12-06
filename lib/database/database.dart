import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

String generateRecordCode(String prefix) {
  final number = Random.secure().nextInt(100000).toString().padLeft(5, '0');
  return '$prefix-$number';
}

class ApiException implements Exception {
  final int statusCode;
  final String message;
  final String? diagnostic;

  const ApiException(this.statusCode, this.message, {this.diagnostic});

  @override
  String toString() => diagnostic == null ? message : '$message ($diagnostic)';
}

class DatabaseApi {
  static const _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: kIsWeb
        ? 'https://vanrental-van-rental.up.railway.app'
        : 'http://10.0.2.2:3000',
  );

  static String get baseUrl => _baseUrl;
  static String? _accessToken;
  static Future<dynamic> Function(
    String method,
    Uri uri,
    Map<String, dynamic>? body,
  )?
  testHandler;

  static String? get accessToken => _accessToken;

  static void setAccessToken(String? token) {
    _accessToken = token;
  }

  static Future<dynamic> get(String path, {Map<String, String>? query}) =>
      _request('GET', path, query: query);

  static Future<dynamic> post(String path, [Map<String, dynamic>? body]) =>
      _request('POST', path, body: body);

  static Future<dynamic> patch(String path, [Map<String, dynamic>? body]) =>
      _request('PATCH', path, body: body);

  static Future<dynamic> put(String path, [Map<String, dynamic>? body]) =>
      _request('PUT', path, body: body);

  static Future<dynamic> delete(String path, [Map<String, dynamic>? body]) =>
      _request('DELETE', path, body: body);

  static Future<dynamic> uploadBytes(
    String path,
    Uint8List bytes,
    String filename,
  ) async {
    final extension = filename.split('.').last.toLowerCase();
    final subtype = switch (extension) {
      'jpg' || 'jpeg' => 'jpeg',
      'png' => 'png',
      'webp' => 'webp',
      _ => throw ArgumentError.value(
        filename,
        'filename',
        'Unsupported image type.',
      ),
    };
    final base = _baseUrl.endsWith('/')
        ? _baseUrl.substring(0, _baseUrl.length - 1)
        : _baseUrl;
    final request = http.MultipartRequest('POST', Uri.parse('$base$path'))
      ..files.add(
        http.MultipartFile.fromBytes(
          'image',
          bytes,
          filename: filename,
          contentType: MediaType('image', subtype),
        ),
      );
    final token = _accessToken;
    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);
    dynamic payload;
    try {
      payload = response.body.isEmpty ? null : jsonDecode(response.body);
    } on FormatException catch (error) {
      throw ApiException(
        response.statusCode,
        'The server returned an invalid response: ${error.message}',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _apiException(response.statusCode, payload);
    }
    return payload;
  }

  static Future<dynamic> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    final base = _baseUrl.endsWith('/')
        ? _baseUrl.substring(0, _baseUrl.length - 1)
        : _baseUrl;
    final uri = Uri.parse('$base$path').replace(queryParameters: query);
    final handler = testHandler;
    if (handler != null) return handler(method, uri, body);

    final headers = <String, String>{'Content-Type': 'application/json'};
    final token = _accessToken;
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    final requestBody = body == null ? null : jsonEncode(body);

    final response = switch (method) {
      'GET' => await http.get(uri, headers: headers),
      'POST' => await http.post(uri, headers: headers, body: requestBody),
      'PATCH' => await http.patch(uri, headers: headers, body: requestBody),
      'PUT' => await http.put(uri, headers: headers, body: requestBody),
      'DELETE' => await http.delete(uri, headers: headers, body: requestBody),
      _ => throw ArgumentError.value(method, 'method'),
    };

    dynamic payload;
    try {
      payload = response.body.isEmpty ? null : jsonDecode(response.body);
    } on FormatException catch (error) {
      throw ApiException(
        response.statusCode,
        'The server returned an invalid response: ${error.message}',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _apiException(response.statusCode, payload);
    }
    return payload;
  }

  static ApiException _apiException(int statusCode, dynamic payload) {
    final message =
        payload is Map<String, dynamic> && payload['error'] is String
        ? payload['error'] as String
        : 'API request failed (HTTP $statusCode).';
    final diagnostic =
        payload is Map<String, dynamic> && payload['diagnostic'] is String
        ? payload['diagnostic'] as String
        : null;
    return ApiException(statusCode, message, diagnostic: diagnostic);
  }
}
