import 'package:core/core.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:jwt_decode/jwt_decode.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

enum SocialLoginType { google, apple }

class SocialLoginInfo {
  final String email;
  final String token;
  final SocialLoginType type;

  SocialLoginInfo({
    required this.email,
    required this.token,
    required this.type,
  });
}

class SocialLoginService {
  /// [googleServerClientId] is the web OAuth client ID. It is required on
  /// Android, and becomes the audience of the Google ID token.
  /// [googleClientId] is the iOS OAuth client ID. It can be omitted when
  /// `GIDClientID` is set in Info.plist.
  SocialLoginService({this.googleClientId, this.googleServerClientId});

  final String? googleClientId;
  final String? googleServerClientId;

  final _googleSignIn = GoogleSignIn.instance;

  // Static because GoogleSignIn.instance is a singleton that must be
  // initialized only once, even if several services are created.
  static Future<void>? _googleInitialization;

  Future<void> _ensureGoogleInitialized() {
    return _googleInitialization ??= _initializeGoogle();
  }

  Future<void> _initializeGoogle() async {
    try {
      await _googleSignIn.initialize(
        clientId: googleClientId,
        serverClientId: googleServerClientId,
      );
    } catch (_) {
      // Let the next sign-in or sign-out retry.
      _googleInitialization = null;
      rethrow;
    }
  }

  Future<SocialLoginInfo?> signInWithSocial(SocialLoginType type) async {
    try {
      switch (type) {
        case SocialLoginType.google:
          return await _signInWithGoogle();
        case SocialLoginType.apple:
          return await _signInWithApple();
      }
    } catch (e) {
      Logger.e('Social login error: $e');
      return null;
    }
  }

  Future<void> signOut() async {
    try {
      await _ensureGoogleInitialized();
      await _googleSignIn.signOut();
    } catch (e) {
      Logger.e('Google Sign-out error: $e');
    }
  }

  Future<SocialLoginInfo?> _signInWithGoogle() async {
    try {
      await _ensureGoogleInitialized();

      GoogleSignInAccount? account =
          await (_googleSignIn.attemptLightweightAuthentication() ??
              Future.value());

      account ??= await _googleSignIn.authenticate();

      final idToken = account.authentication.idToken;
      if (idToken == null) {
        return null;
      }

      return SocialLoginInfo(
        email: account.email,
        token: idToken,
        type: SocialLoginType.google,
      );
    } catch (e) {
      Logger.e('Google Sign-In error: $e');
      return null;
    }
  }

  Future<SocialLoginInfo?> _signInWithApple() async {
    try {
      final result = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );

      final identityToken = result.identityToken;
      if (identityToken == null) {
        return null;
      }

      final email = _extractEmail(identityToken);

      return SocialLoginInfo(
        email: email,
        token: identityToken,
        type: SocialLoginType.apple,
      );
    } catch (e) {
      Logger.e('Apple Sign-In error: $e');
      return null;
    }
  }

  String _extractEmail(String identityToken) {
    final parts = Jwt.parseJwt(identityToken);
    final email = parts['email'];
    if (email is! String) {
      Logger.er('Invalid email in Apple ID token: $email');
      return '';
    }
    return email;
  }
}
