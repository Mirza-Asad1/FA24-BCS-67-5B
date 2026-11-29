import 'package:supabase_flutter/supabase_flutter.dart';

class AuthResult {
  final bool success;
  final String message;
  final bool needsEmailConfirmation;

  const AuthResult({
    required this.success,
    required this.message,
    this.needsEmailConfirmation = false,
  });
}

class AuthService {
  final SupabaseClient _client = Supabase.instance.client;

  User? get currentUser => _client.auth.currentUser;

  Future<AuthResult> register(String email, String password) async {
    try {
      final response = await _client.auth.signUp(
        email: email.trim(),
        password: password,
      );

      // Supabase hides "already registered" emails: identities comes back empty.
      if (response.user != null &&
          (response.user!.identities?.isEmpty ?? false)) {
        return const AuthResult(
          success: false,
          message: 'This email is already registered. Please log in.',
        );
      }

      // With "Confirm email" ON there is no session until the link is clicked.
      if (response.session == null) {
        return const AuthResult(
          success: true,
          needsEmailConfirmation: true,
          message:
              'Registration successful! Check your inbox and confirm your email, then log in.',
        );
      }

      return const AuthResult(
        success: true,
        message: 'Registration successful!',
      );
    } on AuthException catch (e) {
      return AuthResult(success: false, message: _friendly(e.message));
    } catch (_) {
      return const AuthResult(
        success: false,
        message: 'Something went wrong. Check your internet connection.',
      );
    }
  }

  Future<AuthResult> login(String email, String password) async {
    try {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      return const AuthResult(success: true, message: 'Login successful!');
    } on AuthException catch (e) {
      return AuthResult(success: false, message: _friendly(e.message));
    } catch (_) {
      return const AuthResult(
        success: false,
        message: 'Something went wrong. Check your internet connection.',
      );
    }
  }

  /// Fetches the latest user details from the Supabase server.
  Future<User?> fetchUser() async {
    try {
      final response = await _client.auth.getUser();
      return response.user;
    } catch (_) {
      return currentUser;
    }
  }

  Future<void> logout() => _client.auth.signOut();

  String _friendly(String message) {
    final lower = message.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Incorrect email or password.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Please confirm your email first. Check your inbox.';
    }
    if (lower.contains('already registered')) {
      return 'This email is already registered. Please log in.';
    }
    if (lower.contains('rate limit')) {
      return 'Too many attempts. Please wait a few minutes and try again.';
    }
    return message;
  }
}
