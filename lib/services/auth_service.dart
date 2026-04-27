import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  static const _kEmailKey = 'auth_email';

  Future<bool> isSignedIn() async {
    final p = await SharedPreferences.getInstance();
    return p.containsKey(_kEmailKey);
  }

  Future<String?> currentEmail() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kEmailKey);
  }

  /// Mock sign-in (يقبل أي إيميل + أي باسورد > 3 chars)
  Future<void> signIn(String email, String password) async {
    final e = email.trim();
    if (e.isEmpty || password.trim().length < 4) {
      throw Exception('Invalid email or password');
    }
    final p = await SharedPreferences.getInstance();
    await p.setString(_kEmailKey, e);
  }

  Future<void> signOut() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kEmailKey);
  }
}
