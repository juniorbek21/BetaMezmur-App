import 'package:dio/dio.dart';

class AuthSessionException implements Exception {
  AuthSessionException(this.message);
  final String message;
  @override
  String toString() => message;
}

class MobileAuthApi {
  MobileAuthApi({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: 'https://betamezmur-app.onrender.com/api',
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 15),
              headers: {
                'Accept': 'application/json',
                'Content-Type': 'application/json',
              },
            ),
          );

  final Dio _dio;

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String phone,
    String? email,
  }) async {
    try {
      final response = await _dio.post(
        '/auth/mobile/register',
        data: {
          'fullName': fullName.trim(),
          'phone': phone.trim(),
          if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        },
      );

      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (error) {
      throw Exception(_getErrorMessage(error));
    }
  }

  Future<Map<String, dynamic>> recover({
    required String fullName,
    required String phone,
  }) async {
    try {
      final response = await _dio.post(
        '/auth/mobile/recover',
        data: {'fullName': fullName.trim(), 'phone': phone.trim()},
      );

      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (error) {
      throw Exception(_getErrorMessage(error));
    }
  }

  Future<Map<String, dynamic>> refresh(String refreshToken) async {
    try {
      final response = await _dio.post(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );

      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (error) {
      final statusCode = error.response?.statusCode ?? 0;
      final message = _getErrorMessage(error);
      if (statusCode == 401) {
        throw AuthSessionException(message);
      }
      throw Exception(message);
    }
  }

  Future<Map<String, dynamic>> updateProfile({
    required String accessToken,
    required String fullName,
    required String phone,
    String? email,
  }) async {
    try {
      final response = await _dio.put(
        '/auth/mobile/profile',
        options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
        data: {
          'fullName': fullName.trim(),
          'phone': phone.trim(),
          'email': email?.trim() ?? '',
        },
      );

      return Map<String, dynamic>.from(response.data as Map);
    } on DioException catch (error) {
      final statusCode = error.response?.statusCode ?? 0;
      final message = _getErrorMessage(error);
      if (statusCode == 401) {
        throw AuthSessionException(message);
      }
      throw Exception(message);
    }
  }

  Future<void> logout(String refreshToken) async {
    try {
      await _dio.post('/auth/logout', data: {'refreshToken': refreshToken});
    } on DioException catch (error) {
      throw Exception(_getErrorMessage(error));
    }
  }

  String _getErrorMessage(DioException error) {
    final responseData = error.response?.data;

    if (responseData is Map) {
      final message = responseData['message'];

      if (message is String && message.isNotEmpty) {
        return message;
      }

      final errors = responseData['errors'];

      if (errors is List && errors.isNotEmpty) {
        final firstError = errors.first;

        if (firstError is Map && firstError['message'] is String) {
          return firstError['message'] as String;
        }
      }
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return 'Connection timed out.';
    }

    if (error.type == DioExceptionType.connectionError) {
      return 'Unable to connect to the server.';
    }

    return 'Something went wrong.';
  }
}
