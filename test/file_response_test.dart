import 'package:flutter_test/flutter_test.dart';
import 'package:zylix/domain/file.dart';

void main() {
  group('FileResponse.fromJson', () {
    test('parses complete json payload', () {
      final file = FileResponse.fromJson({
        'id': 'abc123',
        'name': 'zylix-2.2.0.apk',
        'mimeType': 'application/vnd.android.package-archive',
        'size': '15728640',
        'lastVersion': '2.2.0',
      });

      expect(file.id, 'abc123');
      expect(file.name, 'zylix-2.2.0.apk');
      expect(file.mimeType, 'application/vnd.android.package-archive');
      expect(file.size, 15728640);
      expect(file.lastVersion, '2.2.0');
    });

    test('uses safe defaults when fields are missing or malformed', () {
      final file = FileResponse.fromJson({'size': 'not-a-number'});

      expect(file.id, '');
      expect(file.name, '');
      expect(file.mimeType, '');
      expect(file.size, 0);
      expect(file.lastVersion, '');
    });
  });
}
