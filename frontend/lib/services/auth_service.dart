import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/user_model.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// AuthService Class
///
/// Singleton service class that provides authentication functionality.
/// Handles communication with authentication endpoints and manages user sessions.
class AuthService {
  // Secure storage instance for JWT tokens and user data
  static const _storage = FlutterSecureStorage();

  // Base URL for API endpoints (development server)
  static final String? _baseUrl = dotenv.env['BASE_URL'];

  static Future<void> Function(String current, String next)? mockChangePassword;

  static Future<String?> getToken() async {
    return await _storage.read(key: 'token');
  }

  // GET CURRENT USER (with token)
  static Future<UserModel?> getCurrentUser() async {

    final token = await _storage.read(key: 'token');

    if (token == null) {
      return null;
    }

    final res = await http.get(
      Uri.parse('$_baseUrl/auth/me'),
      headers: {'Authorization': 'Bearer $token'},
    );


    if (res.statusCode != 200) {
      await _storage.delete(key: 'token');
      await _storage.delete(key: 'userId');
      return null;
    }

    final decoded = jsonDecode(res.body);

    if (decoded['user'] == null) {
      return null;
    }

    return UserModel.fromJson(decoded['user']);
  }

  /// Registers a new user account
  ///
  /// Sends user registration data to /auth/register endpoint.
  /// Handles comprehensive user information including personal details,
  /// contact information, and role preferences.
  ///
  /// @param data Map containing user registration data (name, email, password, etc.)
  /// @throws Exception if registration fails with server error message
  static Future<void> register(Map<String, dynamic> data) async {

    final res = await http.post(
      Uri.parse('$_baseUrl/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(data),
    );


    if (res.statusCode != 201) {
      final msg = jsonDecode(res.body)['message'] ?? 'Registration failed';
      throw Exception(msg);
    }
  }

  /// Authenticates user credentials and establishes session
  ///
  /// Sends login request to /auth/login endpoint with email/password.
  /// On success, securely stores JWT token and user ID, then returns user data.
  /// Used by login screen to authenticate users and start sessions.
  ///
  /// @param data Map containing 'email' and 'password' keys
  /// @return UserModel containing authenticated user information
  /// @throws Exception if login fails with server error message
  static Future<UserModel> login(Map<String, dynamic> data) async {

    final res = await http.post(
      Uri.parse('$_baseUrl/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(data),
    );

    print("Login response status: ${res.statusCode}");
    print("Login response body: ${res.body}");

    if (res.statusCode != 200) {
      final msg = jsonDecode(res.body)['message'] ?? 'Login failed';
      throw Exception(msg);
    }

    final body = jsonDecode(res.body);

    // Save JWT token securely
    final token = body['token'];
    final user = body['user'];
    if (token != null) {
      await _storage.write(key: 'token', value: token);
      await _storage.write(key: 'userId', value: user['id']);
    }

    // Return user data
    return UserModel.fromJson(user);
  }

  /// Logs out the current user and clears session data
  ///
  /// Removes JWT token and user ID from secure storage, effectively
  /// ending the user's authenticated session.
  static Future<void> logout() async {
    await _storage.delete(key: 'token');
    await _storage.delete(key: 'userId');
  }

  /// Changes the authenticated user's password
  ///
  /// Sends password change request to /auth/change-password endpoint.
  /// Requires current password verification for security.
  ///
  /// @param currentPassword User's current password for verification
  /// @param newPassword New password to set
  /// @throws Exception if password change fails or user is not authenticated
  static Future<void> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    if (mockChangePassword != null) {
      return mockChangePassword!(currentPassword, newPassword);
    }

    final token = await _storage.read(key: 'token');
    if (token == null) throw Exception('Not authenticated');

    final res = await http.put(
      Uri.parse('$_baseUrl/auth/change-password'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'currentPassword': currentPassword,
        'newPassword': newPassword,
      }),
    );

    if (res.statusCode != 200) {
      final msg =
          jsonDecode(res.body)['message'] ?? 'Failed to change password';
      throw Exception(msg);
    }
  }

  /// Request password reset code
  static Future<String> forgotPassword(String email) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/auth/forgot-password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email.trim()}),
    );

    final data = jsonDecode(res.body);
    if (res.statusCode != 200) {
      throw Exception(data['message'] ?? 'Failed to request password reset');
    }
    return data['message'] ?? 'Password reset code sent';
  }

  /// Reset password with OTP code
  static Future<String> resetPassword({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/auth/reset-password'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email.trim(),
        'otp': otp.trim(),
        'newPassword': newPassword,
      }),
    );

    final data = jsonDecode(res.body);
    if (res.statusCode != 200) {
      throw Exception(data['message'] ?? 'Failed to reset password');
    }
    return data['message'] ?? 'Password reset successfully';
  }

  /// Deletes the authenticated user's account
  /// Available for all roles except super_admin
  static Future<String> deleteAccount() async {
    final token = await _storage.read(key: 'token');
    if (token == null) throw Exception('Not authenticated');

    final res = await http.delete(
      Uri.parse('$_baseUrl/auth/delete-account'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final data = jsonDecode(res.body);
    if (res.statusCode != 200) {
      throw Exception(data['message'] ?? 'Failed to delete account');
    }

    // Clear local authentication tokens
    await logout();

    return data['message'] ?? 'Account deleted successfully';
  }

  /// Verify account using 6-digit OTP
  static Future<String> verifyOtp({
    required String email,
    required String otp,
  }) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/auth/verify-otp'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email.trim(),
        'otp': otp.trim(),
      }),
    );

    try {
      final data = jsonDecode(res.body);
      if (res.statusCode != 200) {
        throw Exception(data['message'] ?? 'Verification failed');
      }
      return data['message'] ?? 'Account verified successfully';
    } on FormatException {
      if (res.statusCode == 404) {
        throw Exception('Server endpoint not ready yet. Please check email link or try in a minute.');
      }
      throw Exception('Server error (${res.statusCode})');
    }
  }

  /// Resend verification OTP code
  static Future<String> resendOtp(String email) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/auth/resend-otp'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email.trim()}),
    );

    try {
      final data = jsonDecode(res.body);
      if (res.statusCode != 200) {
        throw Exception(data['message'] ?? 'Failed to resend code');
      }
      return data['message'] ?? 'Verification code sent to your email';
    } on FormatException {
      if (res.statusCode == 404) {
        throw Exception('Server endpoint not ready yet. Please try again shortly.');
      }
      throw Exception('Server error (${res.statusCode})');
    }
  }

  /// Send pre-registration OTP for email or mobile
  static Future<Map<String, dynamic>> sendPreOtp({
    required String identifier,
    required String type, // 'email' or 'phone'
  }) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/auth/send-pre-otp'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'identifier': identifier.trim(),
        'type': type,
      }),
    );

    try {
      final data = jsonDecode(res.body);
      if (res.statusCode != 200) {
        throw Exception(data['message'] ?? 'Failed to send verification code');
      }
      return data;
    } on FormatException {
      throw Exception('Server error (${res.statusCode})');
    }
  }

  /// Verify pre-registration OTP for email or mobile
  static Future<String> verifyPreOtp({
    required String identifier,
    required String otp,
  }) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/auth/verify-pre-otp'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'identifier': identifier.trim(),
        'otp': otp.trim(),
      }),
    );

    try {
      final data = jsonDecode(res.body);
      if (res.statusCode != 200) {
        throw Exception(data['message'] ?? 'Verification failed');
      }
      return data['message'] ?? 'Verified successfully!';
    } on FormatException {
      throw Exception('Server error (${res.statusCode})');
    }
  }
}
