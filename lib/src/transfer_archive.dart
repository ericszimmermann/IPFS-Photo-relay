import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class TransferArchive {
  static const _archiveFormat = 'ipfs-photo-relay-backup';
  static const _encryptedFormat = 'ipfs-photo-relay-encrypted';
  static const _version = 1;
  static const _iterations = 120000;

  static Future<Uint8List> encode({
    required Map<String, dynamic> data,
    required String encryptionPassword,
  }) async {
    final archive = <String, dynamic>{
      'format': _archiveFormat,
      'version': _version,
      'data': data,
    };

    if (encryptionPassword.isEmpty) {
      return Uint8List.fromList(utf8.encode(jsonEncode(archive)));
    }

    final random = Random.secure();
    final salt = _randomBytes(random, 16);
    final nonce = _randomBytes(random, 12);
    final secretKey = await _deriveKey(encryptionPassword, salt);
    final secretBox = await AesGcm.with256bits().encrypt(
      utf8.encode(jsonEncode(archive)),
      secretKey: secretKey,
      nonce: nonce,
    );

    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': _encryptedFormat,
          'version': _version,
          'kdf': 'pbkdf2-sha256',
          'iterations': _iterations,
          'cipher': 'aes-256-gcm',
          'salt': base64Encode(salt),
          'nonce': base64Encode(nonce),
          'ciphertext': base64Encode(secretBox.cipherText),
          'mac': base64Encode(secretBox.mac.bytes),
        }),
      ),
    );
  }

  static Future<Map<String, dynamic>> decode({
    required Uint8List bytes,
    required String encryptionPassword,
  }) async {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup file.');
    }

    Map<String, dynamic> archive;
    if (decoded['format'] == _encryptedFormat) {
      if (encryptionPassword.isEmpty) {
        throw const FormatException(
          'This backup is encrypted. Enter its password to import it.',
        );
      }
      if (decoded['version'] != _version ||
          decoded['kdf'] != 'pbkdf2-sha256' ||
          decoded['iterations'] != _iterations ||
          decoded['cipher'] != 'aes-256-gcm') {
        throw const FormatException(
          'This encrypted backup format is not supported.',
        );
      }

      try {
        final salt = base64Decode(decoded['salt'] as String);
        final nonce = base64Decode(decoded['nonce'] as String);
        final ciphertext = base64Decode(decoded['ciphertext'] as String);
        final mac = base64Decode(decoded['mac'] as String);
        if (salt.length != 16 || nonce.length != 12 || mac.length != 16) {
          throw const FormatException('Invalid encrypted backup.');
        }
        final secretKey = await _deriveKey(encryptionPassword, salt);
        final cleartext = await AesGcm.with256bits().decrypt(
          SecretBox(ciphertext, nonce: nonce, mac: Mac(mac)),
          secretKey: secretKey,
        );
        final cleartextJson = jsonDecode(utf8.decode(cleartext));
        if (cleartextJson is! Map<String, dynamic>) {
          throw const FormatException('Invalid backup file.');
        }
        archive = cleartextJson;
      } on SecretBoxAuthenticationError {
        throw const FormatException(
          'Could not decrypt the backup. Check the password and file.',
        );
      } on FormatException {
        rethrow;
      } catch (_) {
        throw const FormatException(
          'Could not decrypt the backup. Check the password and file.',
        );
      }
    } else {
      archive = decoded;
    }

    if (archive['format'] != _archiveFormat ||
        archive['version'] != _version ||
        archive['data'] is! Map<String, dynamic>) {
      throw const FormatException(
        'This file is not a supported IPFS Photo Relay backup.',
      );
    }
    return archive['data'] as Map<String, dynamic>;
  }

  static Future<SecretKey> _deriveKey(String password, List<int> salt) {
    return Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: _iterations,
      bits: 256,
    ).deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt);
  }

  static Uint8List _randomBytes(Random random, int length) =>
      Uint8List.fromList(
        List<int>.generate(length, (_) => random.nextInt(256)),
      );
}
