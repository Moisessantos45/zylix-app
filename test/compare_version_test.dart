import 'package:flutter_test/flutter_test.dart';
import 'package:zylix/presentation/utils/compare_version.dart';

void main() {
  group('compareVersions', () {
    test('returns 0 for equal versions', () {
      expect(compareVersions('2.1.4', '2.1.4'), 0);
      expect(compareVersions('v2.1.0', '2.1'), 0);
    });

    test('returns positive when first version is newer', () {
      expect(compareVersions('2.2.0', '2.1.9'), greaterThan(0));
      expect(compareVersions('3.0.0', '2.9.9'), greaterThan(0));
      expect(compareVersions('2.1.4', '2.1.3'), greaterThan(0));
    });

    test('returns negative when first version is older', () {
      expect(compareVersions('1.9.9', '2.0.0'), lessThan(0));
      expect(compareVersions('2.1.3', '2.1.4'), lessThan(0));
    });
  });

  group('extractVersionFromName', () {
    test('extracts semantic version from APK filename', () {
      expect(extractVersionFromName('zylix-v2.1.4.apk'), '2.1.4');
      expect(extractVersionFromName('zylix_3.0.apk'), '3.0');
    });

    test('returns empty string when no version is found', () {
      expect(extractVersionFromName('zylix-release.apk'), '');
    });
  });
}
