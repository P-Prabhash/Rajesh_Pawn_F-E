// lib/core/config/api_config.dart

import '../../config/constants.dart';

class ApiConfig {
  static String get baseUrl => AppConstants.defaultApiBaseUrl;
  static const Duration timeout = Duration(seconds: 30);
}
