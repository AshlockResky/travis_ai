import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' show MediaType;

import '../app_config.dart';

class TravisApiException implements Exception {
  const TravisApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class TravisApi {
  TravisApi(this.user, {http.Client? client})
      : _client = client ?? http.Client();

  final User user;
  final http.Client _client;

  static const String _authScheme = 'Bearer ';

  Future<Map<String, dynamic>> getUsage() => _request('GET', '/usage');

  Future<Map<String, dynamic>> getLegalStatus() =>
      _request('GET', '/legal/status');

  Future<Map<String, dynamic>> acceptLegal({
    required String birthDate,
    required bool acceptTerms,
    required bool acceptPrivacy,
    bool trainingOptIn = false,
    String? guardianEmail,
  }) =>
      _request('POST', '/legal/accept', body: {
        'birth_date': birthDate,
        'accept_terms': acceptTerms,
        'accept_privacy': acceptPrivacy,
        'training_opt_in': trainingOptIn,
        if (guardianEmail != null) 'guardian_email': guardianEmail,
      });

  Future<Map<String, dynamic>> setTrainingConsent(bool enabled) =>
      _request('PUT', '/legal/training', body: {'enabled': enabled});

  Future<void> deleteAccount() async {
    await _request('DELETE', '/account');
  }

  Future<Map<String, dynamic>> getProfile() => _request('GET', '/profile');

  Future<Map<String, dynamic>> saveProfile(Map<String, dynamic> profile) =>
      _request('PUT', '/profile', body: profile);

  Future<Map<String, dynamic>> sendMessage(
    String text, {
    String mode = 'chat',
    String? sessionId,
    bool webSearch = false,
    String? githubRepository,
  }) =>
      _request('POST', '/chat', body: {
        'text': text,
        'mode': mode,
        if (sessionId != null) 'session_id': sessionId,
        if (webSearch) 'web_search': true,
        if (githubRepository != null) 'github_repository': githubRepository,
      });

  Future<Map<String, dynamic>> githubStatus() =>
      _request('GET', '/github/status');

  Future<Map<String, dynamic>> githubConnect() =>
      _request('GET', '/github/connect');

  Future<List<Map<String, dynamic>>> githubRepositories() async {
    final response = await _request('GET', '/github/repositories');
    final repositories = response['repositories'];
    if (repositories is List) {
      return repositories.whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  Future<Map<String, dynamic>> disconnectGithub() =>
      _request('DELETE', '/github/connection');

  Future<Map<String, dynamic>> generateImage(String prompt) =>
      _request('POST', '/images', body: {'prompt': prompt});

  Future<Map<String, dynamic>> generateCad(String prompt) =>
      _request('POST', '/cad', body: {'prompt': prompt});

  Future<List<Map<String, dynamic>>> getSessions() async {
    final response = await _request('GET', '/sessions');
    final sessions = response['items'];
    if (sessions is List) {
      return sessions.whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  Future<List<Map<String, dynamic>>> getSession(String sessionId) async {
    final response = await _request('GET', '/sessions/$sessionId');
    final messages = response['items'];
    if (messages is List) {
      return messages.whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  Future<Map<String, dynamic>> checkout() =>
      _request('POST', '/billing/checkout', body: const {});

  Future<Map<String, dynamic>> billingPortal() =>
      _request('POST', '/billing/portal', body: const {});

  Future<Map<String, dynamic>> verifyStorePurchase({
    required String provider,
    required String productId,
    String? verificationData,
    String? transactionId,
  }) =>
      _request('POST', '/billing/store/verify', body: {
        'provider': provider,
        'product_id': productId,
        if (verificationData != null) 'verification_data': verificationData,
        if (transactionId != null) 'transaction_id': transactionId,
      });

  Future<String> getStoreAccountBinding(String provider) async {
    final response = await _request(
      'GET',
      '/billing/store/account-binding?provider=${Uri.encodeQueryComponent(provider)}',
    );
    final binding = response['account_binding'];
    if (binding is! String || binding.isEmpty) {
      throw const TravisApiException('Could not create a store account binding.');
    }
    return binding;
  }

  Future<Map<String, dynamic>> uploadFile({
    required String filename,
    required List<int> bytes,
    required String mime,
  }) async {
    final token = await _token();
    final request = http.MultipartRequest('POST', _uri('/files'))
      ..headers['Authorization'] = _authScheme + token
      ..files.add(
        http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: filename,
          contentType: _mediaType(mime),
        ),
      );
    final response = await http.Response.fromStream(await _client.send(request));
    return _decode(response);
  }

  Future<List<Map<String, dynamic>>> listFiles() async {
    final response = await _request('GET', '/files');
    final items = response['items'];
    if (items is List) {
      return items.whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  Future<List<int>> downloadFile(String fileId) => _bytes('/files/$fileId');

  Future<List<int>> downloadFilesZip({List<String> ids = const []}) {
    final query = ids.isEmpty
        ? ''
        : '?${ids.map((id) => 'ids=${Uri.encodeQueryComponent(id)}').join('&')}';
    return _bytes('/files/zip$query');
  }

  Future<Map<String, dynamic>> deleteFile(String fileId) =>
      _request('DELETE', '/files/$fileId');

  Future<String> _token() async {
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw const TravisApiException(
        'Your sign-in expired. Please sign in again.',
      );
    }
    return token;
  }

  Uri _uri(String path) {
    if (AppConfig.apiBaseUrl.isEmpty) {
      throw const TravisApiException(
        'The TRAVIS API URL is not configured for this build.',
      );
    }
    final base = AppConfig.apiBaseUrl.endsWith('/')
        ? AppConfig.apiBaseUrl.substring(0, AppConfig.apiBaseUrl.length - 1)
        : AppConfig.apiBaseUrl;
    return Uri.parse('$base$path');
  }

  MediaType? _mediaType(String mime) {
    try {
      return MediaType.parse(mime);
    } on Object {
      return null;
    }
  }

  Map<String, dynamic> _decode(http.Response response) {
    final decoded = response.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = decoded['detail'];
      throw TravisApiException(
        detail is String
            ? detail
            : 'TRAVIS request failed (${response.statusCode}).',
      );
    }
    return decoded;
  }

  Future<List<int>> _bytes(String path) async {
    final token = await _token();
    late http.Response response;
    try {
      response = await _client.get(
        _uri(path),
        headers: {'Authorization': _authScheme + token, 'Accept': '*/*'},
      );
    } on http.ClientException {
      throw const TravisApiException(
        'Could not reach TRAVIS. Check your connection and try again.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw TravisApiException(_errorDetail(response));
    }
    return response.bodyBytes;
  }

  String _errorDetail(http.Response response) {
    try {
      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final detail = decoded['detail'];
      if (detail is String) return detail;
    } on Object {
      // Non-JSON error body: fall back to the generic message below.
    }
    return 'TRAVIS request failed (${response.statusCode}).';
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final token = await _token();
    final uri = _uri(path);
    final headers = {
      'Authorization': _authScheme + token,
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
    };
    late http.Response response;
    try {
      if (method == 'GET') {
        response = await _client.get(uri, headers: headers);
      } else if (method == 'DELETE') {
        response = await _client.delete(uri, headers: headers);
      } else if (method == 'PUT') {
        response = await _client.put(
          uri,
          headers: headers,
          body: jsonEncode(body ?? const {}),
        );
      } else {
        response = await _client.post(
          uri,
          headers: headers,
          body: jsonEncode(body ?? const {}),
        );
      }
    } on http.ClientException {
      throw const TravisApiException(
        'Could not reach TRAVIS. Check your connection and try again.',
      );
    }
    return _decode(response);
  }

  void close() => _client.close();
}
