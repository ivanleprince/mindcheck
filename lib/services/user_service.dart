// lib/services/user_service.dart
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mindcheck_app/services/api_service.dart';
import '../models/user.dart';

class UserService {
  // Storage keys
  static const String _tokenKey = 'mc_auth_token';
  static const String _userIdKey = 'mc_user_id';
  static const String _usernameKey = 'mc_username';
  static const String _streakKey = 'mc_streak';

  final ApiService api;

  UserService({required this.api});

  // --- REGISTER ---
  /// Now returns a String? - returns null on success, or the error message on failure.
  Future<String?> register(String username, String email, String password) async {
    try {
      final response = await api.register(username, email, password);
      final Map<String, dynamic> data = jsonDecode(response.body);

      if (response.statusCode == 201 || response.statusCode == 200) {
        final user = AppUser.fromJson(data);

        if (user.token != null) {
          api.setToken(user.token!);
        }

        await _saveUserSession(user);
        return null; // Success
      } else {
        // Return the specific error from Django (e.g., "Password too weak")
        return data['error'] ?? "Registration failed";
      }
    } catch (e) {
      debugPrint("❌ Registration Service Error: $e");
      return "Connection error. Is the server running?";
    }
  }

  // --- LOGIN ---
  /// Now returns a String? - returns null on success, or the error message on failure.
  Future<String?> login(String email, String password) async {
    try {
      final response = await api.login(email, password);
      final Map<String, dynamic> data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        final user = AppUser.fromJson(data);

        if (user.token != null) {
          api.setToken(user.token!);
        }

        await _saveUserSession(user);
        return null; // Success
      } else {
        return data['error'] ?? "Invalid credentials";
      }
    } catch (e) {
      debugPrint("❌ Login Service Error: $e");
      return "Connection error. check your internet.";
    }
  }

  // Helper method to write to SharedPreferences
  Future<void> _saveUserSession(AppUser user) async {
    final prefs = await SharedPreferences.getInstance();
    if (user.token != null) await prefs.setString(_tokenKey, user.token!);
    if (user.id != null) await prefs.setInt(_userIdKey, user.id!);
    if (user.username != null) await prefs.setString(_usernameKey, user.username!);
    await prefs.setInt(_streakKey, user.streak ?? 0);
  }

  // --- HELPER GETTERS ---

  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  Future<int> getStreak() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_streakKey) ?? 0;
  }

  Future<void> saveStreak(int streak) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_streakKey, streak);
  }

  // --- SESSION MANAGEMENT ---

  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey) != null;
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    api.setToken(''); 
  }
}