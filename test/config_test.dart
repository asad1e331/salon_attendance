import 'package:flutter_test/flutter_test.dart';
import 'package:salon_attendance/config.dart';

void main() {
  test('accepts http and https and removes a trailing slash', () {
    expect(validateApiUrl('https://salon.example.com/'),
        'https://salon.example.com');
    expect(validateApiUrl(' http://10.0.2.2:8080 '), 'http://10.0.2.2:8080');
  });

  test('rejects values that are not a plain http(s) address', () {
    for (final bad in [
      '',
      'localhost:8080',
      'ftp://salon.example.com',
      'https://user:pass@salon.example.com',
      'https://salon.example.com?key=1',
      'not a url',
    ]) {
      expect(() => validateApiUrl(bad), throwsFormatException, reason: bad);
    }
  });
}
