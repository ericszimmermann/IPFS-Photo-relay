import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ipfs_photo_relay/src/transfer_archive.dart';

void main() {
  test('round-trips an unencrypted backup', () async {
    final bytes = await TransferArchive.encode(
      data: {'history': <dynamic>[]},
      encryptionPassword: '',
    );

    final data = await TransferArchive.decode(
      bytes: bytes,
      encryptionPassword: '',
    );

    expect(data, {'history': <dynamic>[]});
  });

  test('encrypts backups and rejects a wrong password', () async {
    final bytes = await TransferArchive.encode(
      data: {
        'providerConfiguration': {'relay.authToken.pinata': 'secret'},
      },
      encryptionPassword: 'backup password',
    );
    expect(utf8.decode(bytes), isNot(contains('secret')));

    final data = await TransferArchive.decode(
      bytes: bytes,
      encryptionPassword: 'backup password',
    );
    expect(
      (data['providerConfiguration']
          as Map<String, dynamic>)['relay.authToken.pinata'],
      'secret',
    );

    await expectLater(
      TransferArchive.decode(
        bytes: Uint8List.fromList(bytes),
        encryptionPassword: 'wrong password',
      ),
      throwsA(isA<FormatException>()),
    );
  });
}
