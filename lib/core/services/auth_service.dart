// lib/core/services/auth_service.dart

import '../../services/api_service.dart';

class AuthService {
  static Future<Map<String, dynamic>> login(String username, String password) {
    return ApiService.login(username, password);
  }

  static Future<Map<String, dynamic>> verifyOtp(String challengeId, String otp) {
    return ApiService.verifyOtp(challengeId, otp);
  }

  static Future<Map<String, dynamic>> checkSession() {
    return ApiService.getMe();
  }

  static Future<Map<String, dynamic>> logout() {
    return ApiService.logoutApi();
  }
}
