import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

class AuthResult {
  const AuthResult({required this.authenticated, this.message});

  final bool authenticated;
  final String? message;
}

class AuthService {
  AuthService({LocalAuthentication? localAuth})
    : _localAuth = localAuth ?? LocalAuthentication();

  final LocalAuthentication _localAuth;

  Future<bool> isDeviceAuthAvailable() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canBiometrics = await _localAuth.canCheckBiometrics;
      return supported || canBiometrics;
    } on PlatformException {
      return false;
    }
  }

  Future<AuthResult> authenticate({
    String reason = 'Authenticate to unlock Smart Home & Warranty Vault Pro',
  }) async {
    try {
      final available = await isDeviceAuthAvailable();
      if (!available) {
        return const AuthResult(
          authenticated: false,
          message: 'No Fingerprint, Face ID, or Device PIN is configured on this device.',
        );
      }

      final success = await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false,
          useErrorDialogs: true,
        ),
      );
      return AuthResult(
        authenticated: success,
        message: success ? null : 'Authentication was cancelled.',
      );
    } on PlatformException catch (e) {
      return AuthResult(
        authenticated: false,
        message: e.message ?? 'Unable to verify biometrics/PIN on this device.',
      );
    }
  }
}
