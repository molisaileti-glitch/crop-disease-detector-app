// lib/services/diagnosis_service.dart
import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../services/auth_service.dart';
import '../services/ml_service.dart';

class DiagnosisService {

  // ── DIAGNOSE IMAGE ────────────────────────────────
  static Future<Map<String, dynamic>> diagnoseImage(File imageFile) async {
    // Step 1 — Validate image file exists
    if (!await imageFile.exists()) {
      return {'success': false, 'error': 'Image file not found. Please take a new photo.'};
    }

    // Step 2 — Run ML prediction on device
    Map<String, dynamic> prediction;
    try {
      prediction = await MLService.predict(imageFile);
    } catch (e) {
      if (e.toString().contains('Model not loaded')) {
        return {'success': false, 'error': 'AI model failed to load. Please restart the app.'};
      }
      if (e.toString().contains('Could not decode image')) {
        return {'success': false, 'error': 'Could not read this image. Please try a different photo.'};
      }
      return {'success': false, 'error': 'Analysis failed. Please try again with a clearer photo.'};
    }

    // Step 3 — Save result to Django API
    try {
      final token = await AuthService.getAccessToken();

      if (token == null) {
        return {'success': false, 'error': 'You are not logged in. Please log in and try again.'};
      }

      final request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiConfig.diagnose),
      );

      request.headers['Authorization'] = 'Bearer $token';

      request.files.add(
        await http.MultipartFile.fromPath('image', imageFile.path),
      );

      request.fields['disease_name']  = prediction['disease_name'];
      request.fields['friendly_name'] = prediction['friendly_name'];
      request.fields['confidence']    = prediction['confidence'].toString();
      request.fields['treatment']     = prediction['treatment'];
      request.fields['severity']      = prediction['severity'];
      request.fields['crop_type']     = prediction['crop_type'];

      final streamedResponse = await request.send()
          .timeout(const Duration(seconds: 60)); // longer for image upload
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        if (prediction['low_confidence_warning'] == true) {
          data['warning'] = 'Confidence is below 70%. Result may not be accurate — consult an agricultural officer.';
        }
        return {'success': true, 'data': data};
      }

      // Handle specific HTTP errors
      if (response.statusCode == 401) {
        return {'success': false, 'error': 'Session expired. Please log in again.'};
      }
      if (response.statusCode == 429) {
        return {'success': false, 'error': 'You have reached your daily scan limit. Try again tomorrow.'};
      }
      if (response.statusCode >= 500) {
        // Server failed to save but we still have local result — show it
        final data = {
          ...prediction,
          'id': 0,
          'image': '',
          'created_at': DateTime.now().toIso8601String(),
          'warning': 'Result could not be saved to your history due to a server issue.',
        };
        return {'success': true, 'data': data};
      }

      // Any other failure — still show local result
      return {
        'success': true,
        'data': {
          ...prediction,
          'id': 0,
          'image': '',
          'created_at': DateTime.now().toIso8601String(),
          'warning': 'Result shown but not saved to history.',
        }
      };

    } on SocketException {
      // No internet — still show local ML result
      return {
        'success': true,
        'data': {
          ...prediction,
          'id': 0,
          'image': '',
          'created_at': DateTime.now().toIso8601String(),
          'warning': 'No internet connection — result not saved to history.',
        }
      };
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        // Timeout — still show local ML result
        return {
          'success': true,
          'data': {
            ...prediction,
            'id': 0,
            'image': '',
            'created_at': DateTime.now().toIso8601String(),
            'warning': 'Server took too long — result not saved to history.',
          }
        };
      }
      // Unknown error — still show local result
      return {
        'success': true,
        'data': {
          ...prediction,
          'id': 0,
          'image': '',
          'created_at': DateTime.now().toIso8601String(),
          'warning': 'Result shown but not saved due to an unexpected error.',
        }
      };
    }
  }

  // ── GET HISTORY ───────────────────────────────────
  static Future<Map<String, dynamic>> getHistory() async {
    try {
      final headers = await AuthService.getAuthHeaders();
      final response = await http.get(
        Uri.parse(ApiConfig.diagnosisHistory),
        headers: headers,
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      if (response.statusCode == 401) {
        return {'success': false, 'error': 'Session expired. Please log in again.'};
      }
      return {'success': false, 'error': 'Could not load history. Please try again.'};

    } on SocketException {
      return {'success': false, 'error': 'No internet connection.'};
    } catch (e) {
      if (e.toString().contains('TimeoutException')) {
        return {'success': false, 'error': 'Request timed out. Please try again.'};
      }
      return {'success': false, 'error': 'Could not load history. Please try again.'};
    }
  }

  // ── DELETE ────────────────────────────────────────
  static Future<Map<String, dynamic>> deleteDiagnosis(int diagnosisId) async {
    try {
      final headers = await AuthService.getAuthHeaders();
      final response = await http.delete(
        Uri.parse(ApiConfig.diagnosisDetail(diagnosisId)),
        headers: headers,
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode == 204) {
        return {'success': true};
      }
      if (response.statusCode == 404) {
        return {'success': false, 'error': 'Diagnosis not found.'};
      }
      return {'success': false, 'error': 'Could not delete. Please try again.'};

    } on SocketException {
      return {'success': false, 'error': 'No internet connection.'};
    } catch (e) {
      return {'success': false, 'error': 'Could not delete. Please try again.'};
    }
  }

  // ── FEEDBACK ──────────────────────────────────────
  static Future<Map<String, dynamic>> submitFeedback({
    required int diagnosisId,
    required bool wasAccurate,
    String comment = '',
  }) async {
    try {
      final headers = await AuthService.getAuthHeaders();
      final response = await http.post(
        Uri.parse(ApiConfig.diagnosisFeedback(diagnosisId)),
        headers: headers,
        body: jsonEncode({
          'was_accurate': wasAccurate,
          'comment':      comment,
        }),
      ).timeout(const Duration(seconds: 20));

      if (response.statusCode == 201) {
        return {'success': true};
      }
      if (response.statusCode == 400) {
        return {'success': false, 'error': 'You have already submitted feedback for this diagnosis.'};
      }
      return {'success': false, 'error': 'Could not submit feedback. Please try again.'};

    } on SocketException {
      return {'success': false, 'error': 'No internet connection.'};
    } catch (e) {
      return {'success': false, 'error': 'Could not submit feedback. Please try again.'};
    }
  }
}