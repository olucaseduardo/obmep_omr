import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ommc_gabaritos/data/seed_data.dart';
import 'package:ommc_gabaritos/models/ommc_models.dart';

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Manages Firebase Authentication using e-mail and password.
///
/// When `firebaseEnabled` is `true` (i.e. `DefaultFirebaseOptions` is configured
/// and `Firebase.initializeApp` succeeded), every operation talks directly to
/// `FirebaseAuth.instance`. Otherwise it provides a clean local session fallback
/// so the UI can still be previewed before `flutterfire configure` is executed.
class AuthService {
  AuthService({required this.firebaseEnabled});

  final bool firebaseEnabled;
  static const _kRememberMeKey = 'ommc_remember_session';
  static const _kLastEmailKey = 'ommc_last_email';

  FirebaseAuth? get _auth => firebaseEnabled ? FirebaseAuth.instance : null;

  Stream<User?> authStateChanges() {
    if (!firebaseEnabled || _auth == null) {
      return const Stream<User?>.empty();
    }
    return _auth!.authStateChanges();
  }

  User? get currentFirebaseUser => _auth?.currentUser;

  Future<bool> loadRememberSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_kRememberMeKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<String?> loadLastEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_kLastEmailKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveSessionPreferences({
    required bool rememberSession,
    required String email,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kRememberMeKey, rememberSession);
      if (rememberSession) {
        await prefs.setString(_kLastEmailKey, email);
      } else {
        await prefs.remove(_kLastEmailKey);
      }
    } catch (_) {
      // Ignore storage errors on restricted environments.
    }
  }

  Future<UserProfile> signInWithEmailAndPassword({
    required String email,
    required String password,
    required bool rememberSession,
  }) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || !trimmedEmail.contains('@')) {
      throw const AuthException('Informe um e-mail institucional válido.');
    }
    if (password.length < 6) {
      throw const AuthException('A senha deve ter pelo menos 6 caracteres.');
    }

    await _saveSessionPreferences(
      rememberSession: rememberSession,
      email: trimmedEmail,
    );

    if (!firebaseEnabled || _auth == null) {
      return UserProfile(
        uid: SeedData.defaultUser.uid,
        name: _nameFromEmail(trimmedEmail),
        email: trimmedEmail,
        role: 'Comissão OMMC',
        initials: _initialsFromName(_nameFromEmail(trimmedEmail)),
      );
    }

    try {
      if (kIsWeb) {
        await _auth!.setPersistence(
          rememberSession ? Persistence.LOCAL : Persistence.SESSION,
        );
      }
      final cred = await _auth!.signInWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );
      final user = cred.user!;
      final displayName = (user.displayName?.trim().isNotEmpty ?? false)
          ? user.displayName!.trim()
          : _nameFromEmail(user.email ?? trimmedEmail);
      return UserProfile(
        uid: user.uid,
        name: displayName,
        email: user.email ?? trimmedEmail,
        role: 'Comissão OMMC',
        initials: _initialsFromName(displayName),
      );
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseAuth signIn error [${e.code}]: ${e.message}');
      throw AuthException(_mapFirebaseError(e.code, e.message));
    } catch (e) {
      debugPrint('Unexpected signIn error: $e');
      throw const AuthException(
        'Não foi possível conectar ao Firebase Authentication. Verifique sua conexão.',
      );
    }
  }

  Future<UserProfile> createAccountWithEmailAndPassword({
    required String name,
    required String email,
    required String password,
    String role = 'Comissão OMMC',
  }) async {
    final trimmedName = name.trim();
    final trimmedEmail = email.trim();
    if (trimmedName.length < 3) {
      throw const AuthException('Informe o nome completo (mínimo 3 caracteres).');
    }
    if (trimmedEmail.isEmpty || !trimmedEmail.contains('@')) {
      throw const AuthException('Informe um e-mail institucional válido.');
    }
    if (password.length < 6) {
      throw const AuthException('A senha deve ter pelo menos 6 caracteres.');
    }

    if (!firebaseEnabled || _auth == null) {
      return UserProfile(
        uid: 'local-${DateTime.now().millisecondsSinceEpoch}',
        name: trimmedName,
        email: trimmedEmail,
        role: role,
        initials: _initialsFromName(trimmedName),
      );
    }

    try {
      final cred = await _auth!.createUserWithEmailAndPassword(
        email: trimmedEmail,
        password: password,
      );
      final user = cred.user!;
      await user.updateDisplayName(trimmedName);
      return UserProfile(
        uid: user.uid,
        name: trimmedName,
        email: trimmedEmail,
        role: role,
        initials: _initialsFromName(trimmedName),
      );
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseAuth createAccount error [${e.code}]: ${e.message}');
      throw AuthException(_mapFirebaseError(e.code, e.message));
    } catch (e) {
      debugPrint('Unexpected createAccount error: $e');
      throw const AuthException('Não foi possível criar a conta no Firebase.');
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty || !trimmedEmail.contains('@')) {
      throw const AuthException('Informe um e-mail institucional válido para recuperação.');
    }

    if (!firebaseEnabled || _auth == null) {
      return;
    }

    try {
      await _auth!.sendPasswordResetEmail(email: trimmedEmail);
    } on FirebaseAuthException catch (e) {
      debugPrint('FirebaseAuth resetPassword error [${e.code}]: ${e.message}');
      throw AuthException(_mapFirebaseError(e.code, e.message));
    } catch (e) {
      debugPrint('Unexpected resetPassword error: $e');
      throw const AuthException('Erro ao enviar o e-mail de redefinição de senha.');
    }
  }

  Future<void> signOut() async {
    if (firebaseEnabled && _auth != null) {
      await _auth!.signOut();
    }
  }

  static String _nameFromEmail(String email) {
    if (email.toLowerCase().startsWith('camila.araujo')) {
      return 'Camila Araújo';
    }
    final local = email.split('@').first;
    final parts = local
        .split(RegExp(r'[._-]+'))
        .where((p) => p.isNotEmpty)
        .map((p) => '${p[0].toUpperCase()}${p.substring(1).toLowerCase()}')
        .toList();
    return parts.isEmpty ? 'Comissão OMMC' : parts.join(' ');
  }

  static String _initialsFromName(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'CA';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  static String _mapFirebaseError(String code, [String? rawMessage]) {
    final detail = (rawMessage ?? '').trim();
    final upperDetail = detail.toUpperCase();

    if (upperDetail.contains('CONFIGURATION_NOT_FOUND') ||
        code == 'operation-not-allowed') {
      return 'Login por E-mail/Senha não está ativado no Firebase Console '
          '(Authentication → Método de login → E-mail/senha).';
    }
    if (upperDetail.contains('KEYCHAIN') || upperDetail.contains('-34018')) {
      return 'Erro de Keychain no macOS/iOS. Ative Keychain Sharing no Xcode ou teste no simulador iOS / Android.';
    }

    switch (code) {
      case 'user-not-found':
        return 'Nenhuma conta institucional encontrada para este e-mail.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'E-mail ou senha incorretos. Verifique suas credenciais.';
      case 'invalid-email':
        return 'O formato do e-mail institucional é inválido.';
      case 'email-already-in-use':
        return 'Este e-mail já está cadastrado na plataforma.';
      case 'weak-password':
        return 'A senha informada é muito fraca. Use ao menos 6 caracteres.';
      case 'user-disabled':
        return 'Esta conta foi desativada pela administração da OMMC.';
      case 'too-many-requests':
        return 'Muitas tentativas seguidas. Aguarde alguns instantes e tente novamente.';
      case 'network-request-failed':
        return 'Sem conexão com a internet. Verifique sua rede.';
      case 'internal-error':
        return detail.isNotEmpty
            ? 'Erro interno do Firebase Auth: $detail'
            : 'Erro interno do Firebase Auth. Verifique se E-mail/Senha está ativado no Console do Firebase.';
      default:
        return detail.isNotEmpty
            ? 'Falha na autenticação ($code): $detail'
            : 'Falha na autenticação ($code). Tente novamente.';
    }
  }
}
