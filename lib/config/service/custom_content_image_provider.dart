import 'dart:async';
import 'dart:collection';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:zylix/config/service/native_channel.dart';

class ContentUriImageProvider extends ImageProvider<ContentUriImageProvider> {
  final String contentUri;

  /// Límite máximo de miniaturas retenidas en memoria (política LRU).
  static const int maxCacheEntries = 150;
  static final LinkedHashMap<String, Uint8List> _thumbnailCache =
      LinkedHashMap<String, Uint8List>();

  const ContentUriImageProvider(this.contentUri);

  /// Cantidad actual de miniaturas en caché (útil para diagnóstico y pruebas).
  static int get cacheLength => _thumbnailCache.length;

  /// Limpia la caché en memoria de miniaturas.
  static void clearCache() => _thumbnailCache.clear();

  /// Inserta o promueve una entrada en la caché LRU respetando [maxCacheEntries].
  @visibleForTesting
  static void putInCache(String uri, Uint8List bytes) {
    _thumbnailCache.remove(uri);
    _thumbnailCache[uri] = bytes;
    while (_thumbnailCache.length > maxCacheEntries) {
      _thumbnailCache.remove(_thumbnailCache.keys.first);
    }
  }

  /// Obtiene una entrada de la caché LRU y la marca como usada recientemente.
  @visibleForTesting
  static Uint8List? getFromCache(String uri) {
    final bytes = _thumbnailCache.remove(uri);
    if (bytes != null) {
      _thumbnailCache[uri] = bytes;
    }
    return bytes;
  }

  @override
  Future<ContentUriImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<ContentUriImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    ContentUriImageProvider key,
    ImageDecoderCallback decode,
  ) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: 1.0,
      debugLabel: key.contentUri,
      informationCollector: () sync* {
        yield ErrorDescription('contentUri: ${key.contentUri}');
      },
    );
  }

  Future<ui.Codec> _loadAsync(
    ContentUriImageProvider key,
    ImageDecoderCallback decode,
  ) async {
    Uint8List? bytes = getFromCache(key.contentUri);

    if (bytes == null || bytes.isEmpty) {
      bytes = await _loadSingleThumbnail(key.contentUri);
      if (bytes != null && bytes.isNotEmpty) {
        putInCache(key.contentUri, bytes);
      }
    }

    if (bytes == null || bytes.isEmpty) {
      throw StateError('No se pudo cargar imagen: ${key.contentUri}');
    }

    final ui.ImmutableBuffer buffer = await ui.ImmutableBuffer.fromUint8List(
      bytes,
    );
    return decode(buffer);
  }

  Future<Uint8List?> _loadSingleThumbnail(String uri) async {
    try {
      final List<dynamic> result = await NativeChannel.channel.invokeMethod(
        'loadThumbnailsBatch',
        {
          'uris': [uri],
          'configs': [
            {'maxSize': 200, 'quality': 75},
          ],
        },
      );

      if (result.isEmpty) return null;
      final List<int> bytesList = List<int>.from(result[0]);
      if (bytesList.isEmpty) return null;
      return Uint8List.fromList(bytesList);
    } catch (e) {
      debugPrint('Single load error: $e');
      return null;
    }
  }

  static Future<List<Uint8List?>> loadThumbnailsBatch({
    required List<String> uris,
    int maxSize = 200,
    int quality = 75,
  }) async {
    if (uris.isEmpty) return [];

    // Reutilizar miniaturas ya cacheadas y solicitar solo las faltantes.
    final results = List<Uint8List?>.filled(uris.length, null);
    final missingIndices = <int>[];
    final missingUris = <String>[];

    for (int i = 0; i < uris.length; i++) {
      final cached = getFromCache(uris[i]);
      if (cached != null && cached.isNotEmpty) {
        results[i] = cached;
      } else {
        missingIndices.add(i);
        missingUris.add(uris[i]);
      }
    }

    if (missingUris.isEmpty) return results;

    try {
      final List<dynamic> result = await NativeChannel.channel.invokeMethod(
        'loadThumbnailsBatch',
        {
          'uris': missingUris,
          'configs': List.generate(missingUris.length, (_) {
            return {'maxSize': maxSize, 'quality': quality};
          }),
        },
      );

      for (int i = 0; i < result.length && i < missingIndices.length; i++) {
        final List<int> bytesList = List<int>.from(result[i]);
        final targetIdx = missingIndices[i];
        if (bytesList.isNotEmpty) {
          final bytes = Uint8List.fromList(bytesList);
          results[targetIdx] = bytes;
          putInCache(missingUris[i], bytes);
        }
      }
      return results;
    } catch (e) {
      debugPrint('Batch load error: $e');
      return results;
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ContentUriImageProvider && other.contentUri == contentUri;

  @override
  int get hashCode => contentUri.hashCode;
}
