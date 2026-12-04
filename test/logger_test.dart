import 'package:campus_ghost/utils/logger.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Logger sanitization', () {
    test('masks credentials, tokens, emails, and uids in messages', () {
      final log = Logger();
      const input =
          'user=mahasiswa@kampus.ac.id uid=abc123XYZ password=rahasia token=tok999 Bearer xyz.123';
      final sanitized = log.sanitize(input);

      expect(sanitized, isNot(contains('mahasiswa@kampus.ac.id')));
      expect(sanitized, contains('[EMAIL_REDACTED]'));
      expect(sanitized, isNot(contains('abc123XYZ')));
      expect(sanitized, contains('uid=[REDACTED]'));
      expect(sanitized, isNot(contains('rahasia')));
      expect(sanitized, contains('password=[REDACTED]'));
      expect(sanitized, isNot(contains('tok999')));
      expect(sanitized, contains('token=[REDACTED]'));
      expect(sanitized, isNot(contains('xyz.123')));
      expect(sanitized, contains('Bearer [REDACTED]'));
    });

    test('sanitizes error object stored in ring buffer and formatted logs', () {
      final log = Logger();
      log.error(
        'TestModule',
        'Failed for user@kampus.ac.id',
        Exception('Auth failed with token=secret123 for admin@kampus.ac.id'),
      );

      final entries = log.getLogs();
      expect(entries, hasLength(1));
      expect(entries.first.message, isNot(contains('user@kampus.ac.id')));
      expect(entries.first.error.toString(), isNot(contains('secret123')));
      expect(
        entries.first.error.toString(),
        isNot(contains('admin@kampus.ac.id')),
      );

      final exported = log.getFormattedLogs();
      expect(exported, isNot(contains('secret123')));
      expect(exported, isNot(contains('admin@kampus.ac.id')));
      expect(exported, contains('[EMAIL_REDACTED]'));
      expect(exported, contains('token=[REDACTED]'));
    });
  });
}
