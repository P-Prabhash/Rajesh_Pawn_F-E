// lib/services/storage_web.dart

// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

class StorageService {
  static void saveToken(String token) {
    try {
      html.window.localStorage['auth_token'] = token;
      html.window.sessionStorage['auth_token'] = token;
    } catch (_) {}
  }

  static String? getToken() {
    try {
      final token = html.window.localStorage['auth_token'] ?? html.window.sessionStorage['auth_token'];
      if (token != null && token.trim().isNotEmpty) {
        return token.trim();
      }
    } catch (_) {}
    return null;
  }

  static void saveRefreshToken(String refreshToken) {
    try {
      html.window.localStorage['refresh_token'] = refreshToken;
      html.window.sessionStorage['refresh_token'] = refreshToken;
    } catch (_) {}
  }

  static String? getRefreshToken() {
    try {
      final token = html.window.localStorage['refresh_token'] ?? html.window.sessionStorage['refresh_token'];
      if (token != null && token.trim().isNotEmpty) {
        return token.trim();
      }
    } catch (_) {}
    return null;
  }

  static void saveUser(String userJson) {
    try {
      html.window.localStorage['user_data'] = userJson;
      html.window.sessionStorage['user_data'] = userJson;
    } catch (_) {}
  }

  static String? getUser() {
    try {
      final user = html.window.localStorage['user_data'] ?? html.window.sessionStorage['user_data'];
      if (user != null && user.trim().isNotEmpty) {
        return user.trim();
      }
    } catch (_) {}
    return null;
  }

  static void clear() {
    try {
      html.window.localStorage.remove('auth_token');
      html.window.localStorage.remove('refresh_token');
      html.window.localStorage.remove('user_data');
      html.window.sessionStorage.remove('auth_token');
      html.window.sessionStorage.remove('refresh_token');
      html.window.sessionStorage.remove('user_data');
    } catch (_) {}
  }
}
