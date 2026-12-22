import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zylix/config/service/app_system_service.dart';
import 'package:zylix/config/service/image_service.dart';
import 'package:zylix/config/service/pdf_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const testChannel = MethodChannel('com.example.zylix/test_channel');
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(testChannel, (MethodCall call) async {
          calls.add(call);
          switch (call.method) {
            case 'getKeyValueInt':
              return 42;
            case 'getAppVersion':
              return {'version': '2.1.4', 'versionCode': 25};
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(testChannel, null);
  });

  group('Domain services', () {
    test('AppSystemService calls saveKeyValueInt and getKeyValueInt with unified names', () async {
      final service = AppSystemService(channel: testChannel);

      final saved = await service.saveKeyValueInt('theme_mode', 2);
      final loaded = await service.getKeyValueInt('theme_mode');

      expect(saved, isTrue);
      expect(loaded, 42);
      expect(calls[0].method, 'saveKeyValueInt');
      expect(calls[0].arguments, {'key': 'theme_mode', 'value': 2});
      expect(calls[1].method, 'getKeyValueInt');
    });

    test('PdfService.rotatePdfs omits null pageRange and clears cache', () async {
      final systemService = AppSystemService(channel: testChannel);
      final pdfService = PdfService(
        channel: testChannel,
        systemService: systemService,
      );

      await pdfService.rotatePdfs(['uri://doc.pdf'], '/out', angle: 90);

      expect(calls.length, 2);
      expect(calls[0].method, 'rotatePdfs');
      expect(calls[0].arguments, {
        'pdfPaths': ['uri://doc.pdf'],
        'outputDirPath': '/out',
        'angle': 90,
      });
      expect(calls[1].method, 'clearCache');
    });

    test('ImageService.optimizeImage invokes optimizeImages and clears cache', () async {
      final systemService = AppSystemService(channel: testChannel);
      final imageService = ImageService(
        channel: testChannel,
        systemService: systemService,
      );

      await imageService.optimizeImage(['uri://img.jpg'], 80, '/out');

      expect(calls.length, 2);
      expect(calls[0].method, 'optimizeImages');
      expect(calls[1].method, 'clearCache');
    });
  });
}
