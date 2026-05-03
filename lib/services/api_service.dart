// lib/services/api_service.dart
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/foundation.dart';

class ApiService {
  final String baseUrl = 'http://127.0.0.1:8000/api';

  String? _token;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Token $_token',
      };

  /// 1. Login
  Future<http.Response> login(String email, String password) async {
    final url = Uri.parse('$baseUrl/users/login/');
    debugPrint('📡 [POST] Login attempt: $email');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
      );
      debugPrint('📥 Login Response: ${response.statusCode}');
      return response;
    } catch (e) {
      debugPrint('❌ Login Connection Error: $e');
      rethrow;
    }
  }

  /// 2. Register
  Future<http.Response> register(String username, String email, String password) async {
    final url = Uri.parse('$baseUrl/users/register/');
    debugPrint('📡 [POST] Register attempt: $username');
    try {
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'email': email, 'password': password}),
      );
      debugPrint('📥 Register Response: ${response.statusCode}');
      return response;
    } catch (e) {
      debugPrint('❌ Register Connection Error: $e');
      rethrow;
    }
  }

  /// 3. Submit Assessment
  Future<http.Response> submitAssessment(Map<String, dynamic> assessment) async {
    final url = Uri.parse('$baseUrl/assessments/submit/');
    debugPrint('📡 [POST] Submitting Assessment to $url');
    try {
      final response = await http.post(
        url,
        headers: _headers,
        body: jsonEncode(assessment),
      );
      debugPrint('📥 Submit Response: ${response.statusCode}');
      return response;
    } catch (e) {
      debugPrint('❌ Submit Connection Error: $e');
      rethrow;
    }
  }

  /// 4. Fetch History
  Future<List<Map<String, dynamic>>> fetchAssessments() async {
    final url = Uri.parse('$baseUrl/assessments/history/');
    try {
      final res = await http.get(url, headers: _headers);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as List;
        return data.map((e) => e as Map<String, dynamic>).toList();
      }
      return [];
    } catch (e) {
      debugPrint('❌ History Connection Error: $e');
      return [];
    }
  }

  /// 5. Fetch Questions
  Future<List<Map<String, dynamic>>> getQuestions() async {
    final url = Uri.parse('$baseUrl/assessments/questions/');
    try {
      final res = await http.get(url, headers: _headers);
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as List;
        return data.map((e) => e as Map<String, dynamic>).toList();
      }
      throw Exception('Server error');
    } catch (e) {
      debugPrint('❌ Question Fetch Error: $e');
      return [
        {'id': 1, 'text': 'How often do you drink alcohol?'},
        {'id': 2, 'text': 'How stressed do you feel today?'},
      ];
    }
  }

  /// 6. NLP Text Assessment — POST /api/assessments/analyze-text/
  Future<Map<String, dynamic>> analyzeTextAssessment({
    required Map<String, String> answers,
    String notes = '',
    Map<String, int> questionIds = const {},
  }) async {
    final url = Uri.parse('$baseUrl/assessments/analyze-text/');
    debugPrint('📡 [POST] NLP analyze-text');
    try {
      final response = await http.post(
        url,
        headers: _headers,
        body: jsonEncode({
          'answers': answers,
          'notes': notes,
          'question_ids': questionIds,
        }),
      );
      debugPrint('📥 NLP Response: ${response.statusCode}');
      if (response.statusCode == 201) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      }
      throw Exception('Server returned ${response.statusCode}: ${response.body}');
    } catch (e) {
      debugPrint('❌ NLP Analysis Error: $e');
      rethrow;
    }
  }

  /// 7. Download PDF Report
  Future<void> downloadReport() async {
    if (_token == null) {
      debugPrint("❌ Cannot download: No token set.");
      return;
    }

    final dio = Dio();
    final url = '$baseUrl/assessments/export-pdf-report/';

    try {
      Directory? directory;

      try {
        if (Platform.isAndroid) {
          directory = await getExternalStorageDirectory();
        }
      } catch (e) {
        debugPrint("⚠️ External storage unavailable, falling back to internal.");
      }

      directory ??= await getApplicationDocumentsDirectory();

      final String savePath = "${directory.path}/mindcheck_report.pdf";

      debugPrint("📡 [GET] Downloading report from $url");
      debugPrint("📂 Save location: $savePath");

      await dio.download(
        url,
        savePath,
        options: Options(
          headers: {'Authorization': 'Token $_token'},
          responseType: ResponseType.bytes,
        ),
      );

      debugPrint("✅ Report saved to: $savePath");

    } catch (e) {
      debugPrint("❌ Download Report Error: $e");
    }
  }

  /// Set token dynamically
  void setToken(String token) {
    debugPrint('🔑 Token updated: $token');
    _token = token;
  }
}