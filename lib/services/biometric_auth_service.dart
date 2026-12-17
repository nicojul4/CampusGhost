import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

class BiometricCredentials {
  const BiometricCredentials({required this.email, required this.password});

  final String email;
  final String password;
}

/// Stores opted-in sign-in credentials in platform secure storage and gates
/// their use behind the device's enrolled biometrics.
class BiometricAuthService {
  BiometricAuthService({
    LocalAuthentication? localAuthentication,
    FlutterSecureStorage? secureStorage,
  })  : _localAuthentication = localAuthentication ?? LocalAuthentication(),
        _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const _credentialsKey = 'biometric_login_credentials';

  final LocalAuthentication _localAuthentication;
  final FlutterSecureStorage _secureStorage;

  Future<bool> get isEnabled async {
    try {
      return await _secureStorage.containsKey(key: _credentialsKey);
    } catch (_) {
      return false;
    }
  }

  Future<bool> canAuthenticate() async {
    try {
      if (!await _localAuthentication.isDeviceSupported() ||
          !await _localAuthentication.canCheckBiometrics) {
        return false;
      }
      return (await _localAuthentication.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticate() async {
    try {
      if (!await canAuthenticate()) return false;
      return await _localAuthentication.authenticate(
        localizedReason: 'Verifikasi biometrik untuk masuk ke CampusGhost',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> saveCredentials({
    required String email,
    required String password,
  }) async {
    try {
      await _secureStorage.write(
        key: _credentialsKey,
        value: jsonEncode({'email': email.trim(), 'password': password}),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<BiometricCredentials?> readCredentials() async {
    try {
      final raw = await _secureStorage.read(key: _credentialsKey);
      if (raw == null) return null;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final email = decoded['email'] as String?;
      final password = decoded['password'] as String?;
      if (email == null ||
          email.isEmpty ||
          password == null ||
          password.isEmpty) {
        return null;
      }
      return BiometricCredentials(email: email, password: password);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearCredentials() async {
    try {
      await _secureStorage.delete(key: _credentialsKey);
    } catch (_) {
      // A storage issue should not prevent ordinary password sign-in.
    }
  }
}
