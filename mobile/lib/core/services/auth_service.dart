import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:amazon_cognito_identity_dart_2/cognito.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';

class BanException implements Exception {
  final String reason;
  final int daysLeft;
  final String expiresAt;
  const BanException({
    required this.reason,
    required this.daysLeft,
    required this.expiresAt,
  });
}

class UserNotConfirmedException implements Exception {
  final String email;
  const UserNotConfirmedException(this.email);
}

class ExistingUnconfirmedAccountException implements Exception {
  final String email;
  const ExistingUnconfirmedAccountException(this.email);
}

class AuthService extends ChangeNotifier {
  // Singleton
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  // AWS Cognito Config
  final _userPool = CognitoUserPool(
    AppConfig.cognitoUserPoolId,
    AppConfig.cognitoClientId,
  );

  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  User? _currentUser;
  bool _isLoading = false;
  CognitoUserSession? _session;

  User? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoading => _isLoading;
  bool get isExpert =>
      _currentUser?.role == 'Expert' || _currentUser?.role == 'Admin';
  bool get isAdmin => _currentUser?.role == 'Admin';
  String? get idToken => _session?.getIdToken().getJwtToken();

  String _normalizeEmail(String email) => email.trim().toLowerCase();

  Future<String?> getValidToken() async {
    if (_session != null && !_session!.isValid()) {
      await tryAutoLogin();
    }
    return _session?.isValid() == true ? idToken : null;
  }

  bool _shouldClearStoredCredentials(CognitoClientException e) {
    final msg = (e.message ?? '').toLowerCase();
    final code = (e.code ?? '').toLowerCase();
    return msg.contains('disabled') ||
        msg.contains('not authorized') ||
        msg.contains('refresh token has expired') ||
        msg.contains('invalid refresh token') ||
        msg.contains('revoked') ||
        msg.contains('user does not exist') ||
        code.contains('notauthorized') ||
        code.contains('usernotfound');
  }

  Future<void> _cacheUser(User user) async {
    await _secureStorage.write(key: 'user_name', value: user.name);
    await _secureStorage.write(key: 'user_role', value: user.role);
    if (user.photoUrl != null && user.photoUrl!.isNotEmpty) {
      await _secureStorage.write(key: 'user_photo_url', value: user.photoUrl);
    } else {
      await _secureStorage.delete(key: 'user_photo_url');
    }
  }

  Future<void> _restoreCachedUser(String email) async {
    final name = await _secureStorage.read(key: 'user_name');
    final role = await _secureStorage.read(key: 'user_role');
    final photoUrl = await _secureStorage.read(key: 'user_photo_url');
    final fallbackName = email.isNotEmpty ? email.split('@')[0] : 'User';

    _currentUser = User(
      id: _session?.getIdToken().getSub() ?? email,
      email: email,
      name: (name != null && name.isNotEmpty) ? name : fallbackName,
      role: (role != null && role.isNotEmpty) ? role : 'User',
      photoUrl: photoUrl,
    );
  }

  Future<void> _clearLocalSession() async {
    await _secureStorage.delete(key: 'user_email');
    await _secureStorage.delete(key: 'user_refresh_token');
    await _secureStorage.delete(key: 'user_name');
    await _secureStorage.delete(key: 'user_role');
    await _secureStorage.delete(key: 'user_photo_url');
    _currentUser = null;
    _session = null;
  }

  /// Attempts to restore session from secure storage on app startup
  Future<void> tryAutoLogin() async {
    _isLoading = true;
    notifyListeners();

    try {
      final email = await _secureStorage.read(key: 'user_email');
      final refreshTokenString = await _secureStorage.read(
        key: 'user_refresh_token',
      );

      if (email == null || refreshTokenString == null) {
        _isLoading = false;
        notifyListeners();
        return;
      }

      if (email.isNotEmpty && refreshTokenString.isNotEmpty) {
        final cognitoUser = CognitoUser(email, _userPool);
        final refreshToken = CognitoRefreshToken(refreshTokenString);

        _session = await cognitoUser.refreshSession(refreshToken);

        if (_session?.isValid() == true) {
          await _fetchUserAttributes(cognitoUser, email);
        } else {
          await _clearLocalSession();
        }
      }
    } on CognitoClientException catch (e) {
      // If disabled/banned, log them out silently — they'll see the ban message on next login
      debugPrint('Auto-login failed: ${e.message}');
      final email = await _secureStorage.read(key: 'user_email');
      if (_shouldClearStoredCredentials(e)) {
        await _clearLocalSession();
      } else if (email != null && email.isNotEmpty) {
        await _restoreCachedUser(email);
      }
    } catch (e) {
      debugPrint('Auto-login deferred: $e');
      final email = await _secureStorage.read(key: 'user_email');
      if (email != null && email.isNotEmpty) {
        await _restoreCachedUser(email);
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Fetches ban info from the public backend endpoint.
  Future<BanException?> _fetchBanInfo(String email) async {
    try {
      final uri = Uri.parse(
        '${AppConfig.apiBaseUrl}/ban-info?email=${Uri.encodeComponent(email)}',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        if (data['banned'] == true || (data['banned'] != false && data['ban_reason'] != null)) {
          return BanException(
            reason: data['ban_reason'] ?? 'Violation of community guidelines',
            daysLeft: data['days_left'] ?? 0,
            expiresAt: data['ban_expires'] ?? '',
          );
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> login(String email, String password) async {
    _isLoading = true;
    notifyListeners();
    final normalizedEmail = _normalizeEmail(email);

    try {
      final cognitoUser = CognitoUser(normalizedEmail, _userPool);
      final authDetails = AuthenticationDetails(
        username: normalizedEmail,
        password: password,
      );

      _session = await cognitoUser.authenticateUser(authDetails);

      if (_session?.getRefreshToken() != null) {
        await _secureStorage.write(key: 'user_email', value: normalizedEmail);
        await _secureStorage.write(
          key: 'user_refresh_token',
          value: _session!.getRefreshToken()!.getToken()!,
        );
      }

      await _fetchUserAttributes(cognitoUser, normalizedEmail);
    } on CognitoClientException catch (e) {
      debugPrint('Cognito Login Error: ${e.message}');
      _isLoading = false;
      notifyListeners();

      final msg = e.message ?? '';
      if (msg.toLowerCase().contains('user is disabled') ||
          msg.toLowerCase().contains('disabled')) {
        final banInfo = await _fetchBanInfo(normalizedEmail);
        if (banInfo != null) throw banInfo;
        throw Exception(
          'Your account has been suspended. Please contact support.',
        );
      }
      if (msg.toLowerCase().contains('user is not confirmed') ||
          e.code == 'UserNotConfirmedException') {
        throw UserNotConfirmedException(normalizedEmail);
      }
      throw Exception(msg.isNotEmpty ? msg : 'Login failed');
    } on CognitoUserConfirmationNecessaryException {
      _isLoading = false;
      notifyListeners();
      throw UserNotConfirmedException(normalizedEmail);
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      if (e is BanException || e is UserNotConfirmedException) rethrow;
      debugPrint('Login Error: $e');
      throw Exception('An unexpected error occurred');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  DateTime? _lastBanCheck;

  /// Proactively checks if the user's account has been disabled (banned)
  /// Can be called on app resume or periodically.
  Future<void> checkBanStatus() async {
    if (!isAuthenticated || _currentUser == null) return;

    final now = DateTime.now();
    if (_lastBanCheck != null && now.difference(_lastBanCheck!).inMinutes < 10) {
      return;
    }
    _lastBanCheck = now;

    try {
      final banInfo = await _fetchBanInfo(_currentUser!.email);
      if (banInfo != null) {
        debugPrint('User is banned. Logging out.');
        await logout();
      }
    } catch (_) {
      // Ignore network errors
    }
  }

  /// Helper to fetch attributes and set _currentUser
  Future<void> _fetchUserAttributes(
    CognitoUser cognitoUser,
    String email,
  ) async {
    // Get User Attributes
    final attributes = await cognitoUser.getUserAttributes();

    String name = '';
    String? photoUrl;

    if (attributes != null) {
      for (var attr in attributes) {
        if (attr.getName() == 'name') {
          name = attr.getValue() ?? '';
        } else if (attr.getName() == 'picture') {
          photoUrl = attr.getValue();
        }
      }
    }

    // Fallback to email username if name wasn't set during signup
    if (name.isEmpty && email.isNotEmpty) {
      name = email.split('@')[0];
    }

    String role = 'User';
    // Check attributes for role
    for (var attr in attributes ?? []) {
      if (attr.getName() == 'custom:role') {
        role = attr.getValue();
        break;
      }
    }

    _currentUser = User(
      id: _session?.getIdToken().getSub() ?? 'unknown',
      email: email,
      name: name,
      role: role,
      photoUrl: photoUrl,
    );
    await _cacheUser(_currentUser!);
  }

  Future<void> signup(String name, String email, String password) async {
    _isLoading = true;
    notifyListeners();
    final normalizedEmail = _normalizeEmail(email);

    try {
      final userAttributes = [
        AttributeArg(name: 'name', value: name.trim()),
        AttributeArg(name: 'email', value: normalizedEmail),
      ];

      await _userPool.signUp(
        normalizedEmail,
        password,
        userAttributes: userAttributes,
      );
    } on CognitoClientException catch (e) {
      debugPrint('Cognito Signup Error: ${e.message}');
      final message = e.message ?? '';
      final lowerMessage = message.toLowerCase();
      final isExistingAccount =
          e.code == 'UsernameExistsException' ||
          lowerMessage.contains('already exists') ||
          lowerMessage.contains('user already exists');

      if (isExistingAccount) {
        try {
          await resendConfirmationCode(normalizedEmail);
          throw ExistingUnconfirmedAccountException(normalizedEmail);
        } on ExistingUnconfirmedAccountException {
          rethrow;
        } catch (resendError) {
          final resendMessage = resendError.toString().toLowerCase();
          if (resendMessage.contains('already confirmed')) {
            throw Exception(
              'An account with this email already exists. Please log in or use Forgot Password.',
            );
          }
          throw Exception(
            'This signup is unfinished, but we could not resend the code right now. Try logging in with this email and password, then tap Resend.',
          );
        }
      }
      throw Exception(e.message ?? 'Signup failed');
    } catch (e) {
      debugPrint('Signup Error: $e');
      if (e is ExistingUnconfirmedAccountException) rethrow;
      throw Exception('An unexpected error occurred');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> confirmSignup(String email, String code) async {
    _isLoading = true;
    notifyListeners();
    final normalizedEmail = _normalizeEmail(email);

    try {
      final cognitoUser = CognitoUser(normalizedEmail, _userPool);
      await cognitoUser.confirmRegistration(code);
    } on CognitoClientException catch (e) {
      debugPrint('Cognito Confirmation Error: ${e.message}');
      throw Exception(e.message ?? 'Confirmation failed');
    } catch (e) {
      debugPrint('Confirmation Error: $e');
      throw Exception('Invalid code or error occurred');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> resendConfirmationCode(String email) async {
    final normalizedEmail = _normalizeEmail(email);
    try {
      final cognitoUser = CognitoUser(normalizedEmail, _userPool);
      await cognitoUser.resendConfirmationCode();
    } on CognitoClientException catch (e) {
      debugPrint('Cognito Resend Error: ${e.message}');
      throw Exception(e.message ?? 'Failed to resend code');
    } catch (e) {
      debugPrint('Resend Error: $e');
      throw Exception('Failed to resend code');
    }
  }

  /// Sends a password reset code to the user's email via Cognito
  Future<void> forgotPassword(String email) async {
    final normalizedEmail = _normalizeEmail(email);
    try {
      final cognitoUser = CognitoUser(normalizedEmail, _userPool);
      await cognitoUser.forgotPassword();
    } on CognitoClientException catch (e) {
      debugPrint('Cognito ForgotPassword Error: ${e.message}');
      throw Exception(e.message ?? 'Failed to send reset code');
    } catch (e) {
      debugPrint('ForgotPassword Error: $e');
      throw Exception('Failed to send reset code');
    }
  }

  /// Confirms the password reset with the code and new password
  Future<void> confirmForgotPassword(
    String email,
    String code,
    String newPassword,
  ) async {
    final normalizedEmail = _normalizeEmail(email);
    try {
      final cognitoUser = CognitoUser(normalizedEmail, _userPool);
      await cognitoUser.confirmPassword(code, newPassword);
    } on CognitoClientException catch (e) {
      debugPrint('Cognito ConfirmPassword Error: ${e.message}');
      throw Exception(e.message ?? 'Failed to reset password');
    } catch (e) {
      debugPrint('ConfirmPassword Error: $e');
      throw Exception('Failed to reset password');
    }
  }

  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();

    final cognitoUser = _currentUser != null
        ? CognitoUser(_currentUser!.email, _userPool)
        : null;
    await cognitoUser?.signOut();

    await _clearLocalSession();
    _isLoading = false;
    notifyListeners();
  }

  void updateUser({String? name, String? photoUrl}) {
    if (_currentUser == null) return;

    _currentUser = User(
      id: _currentUser!.id,
      email: _currentUser!.email,
      name: name ?? _currentUser!.name,
      role: _currentUser!.role,
      photoUrl: photoUrl ?? _currentUser!.photoUrl,
    );
    unawaited(_cacheUser(_currentUser!));
    notifyListeners();
  }
}

class User {
  final String id;
  final String email;
  final String name;
  final String role;
  final String? photoUrl;

  User({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    this.photoUrl,
  });
}
