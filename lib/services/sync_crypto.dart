import 'dart:convert';

import 'package:cryptography/cryptography.dart';

/// Verschlüsselt den Abgleich-Stand mit einer Passphrase (AES-256-GCM, Schlüssel per PBKDF2),
/// damit Ordner-Dienste und WebDAV-Server keine lesbaren Kundendaten sehen.
class SyncCrypto {
  SyncCrypto(this.passphrase);

  final String passphrase;
  static final _aes = AesGcm.with256bits();
  static const _iter = 120000;
  final _keys = <String, SecretKey>{};

  static bool istVerschluesselt(String text) {
    try {
      final m = jsonDecode(text);
      return m is Map && m['v'] == 1 && m['ct'] is String;
    } catch (_) {
      return false;
    }
  }

  Future<SecretKey> _key(List<int> salt) async {
    final id = base64.encode(salt);
    return _keys[id] ??= await Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: _iter,
      bits: 256,
    ).deriveKeyFromPassword(password: passphrase, nonce: salt);
  }

  Future<String> verschluesseln(String klartext, {List<int>? salt}) async {
    salt ??= _aes.newNonce(); // 12 Byte Zufall genügen als Salt
    final box = await _aes.encrypt(utf8.encode(klartext), secretKey: await _key(salt));
    return jsonEncode({
      'v': 1,
      'salt': base64.encode(salt),
      'nonce': base64.encode(box.nonce),
      'ct': base64.encode(box.cipherText),
      'mac': base64.encode(box.mac.bytes),
    });
  }

  /// Wirft [FormatException], wenn die Passphrase nicht stimmt oder die Datei beschädigt ist.
  Future<String> entschluesseln(String text) async {
    try {
      final m = jsonDecode(text) as Map<String, dynamic>;
      final salt = base64.decode(m['salt'] as String);
      final box = SecretBox(
        base64.decode(m['ct'] as String),
        nonce: base64.decode(m['nonce'] as String),
        mac: Mac(base64.decode(m['mac'] as String)),
      );
      return utf8.decode(await _aes.decrypt(box, secretKey: await _key(salt)));
    } catch (_) {
      throw const FormatException('Die Passphrase stimmt nicht oder die Datei ist beschädigt.');
    }
  }
}
