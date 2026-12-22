import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:zylix/config/service/custom_content_image_provider.dart';

void main() {
  group('ContentUriImageProvider LRU cache', () {
    setUp(ContentUriImageProvider.clearCache);
    tearDown(ContentUriImageProvider.clearCache);

    test('enforces maxCacheEntries limit and evicts oldest entry', () {
      for (int i = 0; i < ContentUriImageProvider.maxCacheEntries + 5; i++) {
        ContentUriImageProvider.putInCache(
          'content://img/$i',
          Uint8List.fromList([i % 256]),
        );
      }

      expect(
        ContentUriImageProvider.cacheLength,
        ContentUriImageProvider.maxCacheEntries,
      );
      expect(ContentUriImageProvider.getFromCache('content://img/0'), isNull);
      expect(
        ContentUriImageProvider.getFromCache(
          'content://img/${ContentUriImageProvider.maxCacheEntries + 4}',
        ),
        isNotNull,
      );
    });

    test('accessing an entry promotes it so it is not evicted next', () {
      ContentUriImageProvider.putInCache('content://a', Uint8List.fromList([1]));
      for (int i = 1; i < ContentUriImageProvider.maxCacheEntries; i++) {
        ContentUriImageProvider.putInCache(
          'content://item/$i',
          Uint8List.fromList([2]),
        );
      }

      // Access 'content://a' to promote it to most recently used
      expect(ContentUriImageProvider.getFromCache('content://a'), isNotNull);

      // Insert one more item; 'content://item/1' should be evicted instead of 'content://a'
      ContentUriImageProvider.putInCache('content://new', Uint8List.fromList([3]));
      expect(ContentUriImageProvider.getFromCache('content://a'), isNotNull);
      expect(ContentUriImageProvider.getFromCache('content://item/1'), isNull);
    });
  });
}
