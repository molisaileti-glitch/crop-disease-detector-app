// lib/services/auth_service.dart
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/api_config.dart';

class AuthService {
  static const _storage        = FlutterSecureStorage();
  static const _accessTokenKey  = 'access_token';
  static const _refreshTokenKey = 'refresh_token';
  static const _usernameKey     = 'username';

  // ── REGISTER ─────────────────────────────────────
  static Future<Map<String, dynamic>> register({
    required String username,
    required String email,
    required String phoneNumber,
    required String location,
    required String password,
    required String password2,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(ApiConfig.register),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username':     username,
          'email':        email,
          'phone_number': phoneNumber,
          'location':     location,
          'password':     password,
          'password2':    password2,
        }),
      ).timeout(const Duration(seconds: 30));

      final data = jsonDecode(response.body);

      if (response.statusCode == 201) {
        await _saveTokens(
          accessToken:  data['tokens']['access'],
          refreshToken: data['tokens']['refresh'],
          username:     data['user']['username'],
        );
        return {'success': true, 'data': data};
      }

      // Parse error cleanly
      return {'success': false, 'error': _parseError(response.statusCode, data)};

    } on SocketException {
      return {'success': false, 'error': 'No internet connection. Please check your network.'};
    } on HttpException {
      return {'success': false, 'error': 'Server is unreachable. Please try again later.'};
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        return {'success': false, 'error': 'Request timed out. The server may be starting up — try again in 30 seconds.'};
      }
      return {'success': false, 'error': 'Something went wrong. Please try again.'};
    }
  }

  // ── LOGIN ─────────────────────────────────────────
  static Future<Map<String, dynamic>> login({
    required String username,
    required String password,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(ApiConfig.login),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': username,
          'password': password,
        }),
      ).timeout(const Duration(seconds: 30));

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        await _saveTokens(
          accessToken:  data['tokens']['access'],
          refreshToken: data['tokens']['refresh'],
          username:     data['user']['username'],
        );
        return {'success': true, 'data': data};
      }

      return {'success': false, 'error': _parseError(response.statusCode, data)};

    } on SocketException {
      return {'success': false, 'error': 'No internet connection. Please check your network.'};
    } on HttpException {
      return {'success': false, 'error': 'Server is unreachable. Please try again later.'};
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        return {'success': false, 'error': 'Request timed out. The server may be starting up — try again in 30 seconds.'};
      }
      return {'success': false, 'error': 'Something went wrong. Please try again.'};
    }
  }

  // ── LOGOUT ────────────────────────────────────────
  static Future<void> logout() async {
    try {
      final refreshToken = await getRefreshToken();
      final accessToken  = await getAccessToken();
      if (refreshToken != null && accessToken != null) {
        await http.post(
          Uri.parse(ApiConfig.logout),
          headers: {
            'Content-Type':  'application/json',
            'Authorization': 'Bearer $accessToken',
          },
          body: jsonEncode({'refresh': refreshToken}),
        ).timeout(const Duration(seconds: 10));
      }
    } catch (_) {
      // Silent fail — always clear tokens regardless
    } finally {
      await _clearTokens();
    }
  }

  // ── ERROR PARSER ──────────────────────────────────
  // Converts messy Django errors into clean messages
  static String _parseError(int statusCode, dynamic data) {
    // Handle rate limiting
    if (statusCode == 429) {
      return 'Too many attempts. Please wait a few minutes and try again.';
    }

    // Handle server errors
    if (statusCode >= 500) {
      return 'Server error. Please try again later.';
    }

    // Handle unauthorized
    if (statusCode == 401) {
      return 'Incorrect username or password. Please try again.';
    }

    // Handle validation errors from Django
    // Django returns: {"username": ["This field is required."]}
    if (data is Map) {
      // Check for top-level error key first
      if (data.containsKey('error')) {
        return data['error'].toString();
      }

      // Parse field-level validation errors
      final messages = <String>[];
      data.forEach((field, errors) {
        final fieldName = _friendlyFieldName(field);
        if (errors is List && errors.isNotEmpty) {
          messages.add('$fieldName: ${errors.first}');
        } else if (errors is String) {
          messages.add('$fieldName: $errors');
        }
      });

      if (messages.isNotEmpty) return messages.join('\n');
    }

    return 'Something went wrong. Please try again.';
  }

  // Converts Django field names to human readable
  static String _friendlyFieldName(String field) {
    const names = {
      'username':     'Username',
      'email':        'Email',
      'phone_number': 'Phone number',
      'location':     'Location',
      'password':     'Password',
      'password2':    'Confirm password',
      'non_field_errors': '',
    };
    return names[field] ?? field;
  }

  // ── TOKEN HELPERS ─────────────────────────────────
  static Future<void> _saveTokens({
    required String accessToken,
    required String refreshToken,
    required String username,
  }) async {
    await _storage.write(key: _accessTokenKey,  value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
    await _storage.write(key: _usernameKey,     value: username);
  }

  static Future<void> _clearTokens() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _usernameKey);
  }

  static Future<String?> getAccessToken()  async =>
      await _storage.read(key: _accessTokenKey);

  static Future<String?> getRefreshToken() async =>
      await _storage.read(key: _refreshTokenKey);

  static Future<String?> getUsername()     async =>
      await _storage.read(key: _usernameKey);

  static Future<bool> isLoggedIn() async =>
      await getAccessToken() != null;

  static Future<Map<String, String>> getAuthHeaders() async {
    final token = await getAccessToken();
    return {
      'Authorization': 'Bearer $token',
      'Content-Type':  'application/json',
    };
  }
}
