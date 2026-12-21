import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/core/widgets/marketplace_image_picker.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/services/marketplace_storage_service.dart';

void main() {
  final validJpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]);
  final validPng = Uint8List.fromList([
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
    0x00,
    0x00,
    0x00,
    0x0D,
  ]);
  final validWebp = Uint8List.fromList([
    0x52, 0x49, 0x46, 0x46, // RIFF
    0x10, 0x00, 0x00, 0x00,
    0x57, 0x45, 0x42, 0x50, // WEBP
  ]);

  group('MarketplaceStorageService validation', () {
    test('detects genuine JPEG, PNG, and WebP magic bytes', () {
      expect(
        MarketplaceStorageService.detectImageMimeType(validJpeg),
        'image/jpeg',
      );
      expect(
        MarketplaceStorageService.detectImageMimeType(validPng),
        'image/png',
      );
      expect(
        MarketplaceStorageService.detectImageMimeType(validWebp),
        'image/webp',
      );
    });

    test('rejects empty files and spoofed extensions', () {
      expect(
        () => MarketplaceStorageService.validateImageBytes(
          bytes: Uint8List(0),
          originalFileName: 'empty.png',
        ),
        throwsA(isA<ValidationException>()),
      );

      final fakeJpg = Uint8List.fromList('<svg>not a jpeg</svg>'.codeUnits);
      expect(
        () => MarketplaceStorageService.validateImageBytes(
          bytes: fakeJpg,
          originalFileName: 'spoofed.jpg',
        ),
        throwsA(isA<ValidationException>()),
      );

      final pdfBytes = Uint8List.fromList('%PDF-1.7'.codeUnits);
      expect(
        () => MarketplaceStorageService.validateImageBytes(
          bytes: pdfBytes,
          originalFileName: 'invoice.png',
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('rejects oversized files (> 5 MiB)', () {
      final oversized = Uint8List(
        MarketplaceStorageService.maxImageSizeBytes + 1,
      );
      oversized[0] = 0xFF;
      oversized[1] = 0xD8;
      oversized[2] = 0xFF;

      expect(
        () => MarketplaceStorageService.validateImageBytes(
          bytes: oversized,
          originalFileName: 'huge.jpg',
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('builds unique owner-scoped object paths and rejects bad UIDs', () {
      final p1 = MarketplaceStorageService.buildObjectPath(
        ownerUserId: '11111111-1111-1111-1111-111111111111',
        extension: 'png',
      );
      final p2 = MarketplaceStorageService.buildObjectPath(
        ownerUserId: '11111111-1111-1111-1111-111111111111',
        extension: 'png',
      );
      expect(p1, startsWith('11111111-1111-1111-1111-111111111111/'));
      expect(p1, endsWith('.png'));
      expect(p1, isNot(equals(p2)));

      expect(
        () => MarketplaceStorageService.buildObjectPath(
          ownerUserId: '../other',
          extension: 'png',
        ),
        throwsA(isA<UnauthorizedException>()),
      );
    });

    test('extractOwnedObjectPath protects external and cross-user URLs', () {
      const uid = '11111111-1111-1111-1111-111111111111';
      const otherUid = '22222222-2222-2222-2222-222222222222';
      const host = 'apmdfqjbyujecrvvyvco.supabase.co';

      const validUrl =
          'https://$host/storage/v1/object/public/material-images/$uid/123_abc.png';
      expect(
        MarketplaceStorageService.extractOwnedObjectPath(
          imageUrl: validUrl,
          bucket: 'material-images',
          ownerUserId: uid,
          expectedStorageHost: host,
        ),
        '$uid/123_abc.png',
      );

      // Cross-user URL rejected
      const otherUserUrl =
          'https://$host/storage/v1/object/public/material-images/$otherUid/123_abc.png';
      expect(
        MarketplaceStorageService.extractOwnedObjectPath(
          imageUrl: otherUserUrl,
          bucket: 'material-images',
          ownerUserId: uid,
          expectedStorageHost: host,
        ),
        isNull,
      );

      // External URL rejected
      const externalUrl =
          'https://example.com/storage/v1/object/public/material-images/$uid/123_abc.png';
      expect(
        MarketplaceStorageService.extractOwnedObjectPath(
          imageUrl: externalUrl,
          bucket: 'material-images',
          ownerUserId: uid,
          expectedStorageHost: host,
        ),
        isNull,
      );

      // Wrong bucket rejected
      const wrongBucketUrl =
          'https://$host/storage/v1/object/public/equipment-images/$uid/123_abc.png';
      expect(
        MarketplaceStorageService.extractOwnedObjectPath(
          imageUrl: wrongBucketUrl,
          bucket: 'material-images',
          ownerUserId: uid,
          expectedStorageHost: host,
        ),
        isNull,
      );
    });
  });

  group('Storage UI widgets', () {
    testWidgets('ConstructionVisual preserves placeholder when imageUrl null', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ConstructionVisual(
              icon: Icons.inventory_2_outlined,
              label: 'Cement & Concrete',
              height: 112,
            ),
          ),
        ),
      );
      expect(find.text('Cement & Concrete'), findsOneWidget);
      expect(find.byIcon(Icons.inventory_2_outlined), findsWidgets);
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('MarketplaceImagePicker shows select, error, and remove', (
      tester,
    ) async {
      var removed = false;
      final selected = MarketplaceStorageService.validateImageBytes(
        bytes: validPng,
        originalFileName: 'cement.png',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MarketplaceImagePicker(
              label: 'Material Image',
              selectedImage: null,
              errorMessage: 'Image exceeds the 5 MB maximum size limit.',
              onImageSelected: (_) {},
              onImageRemoved: () => removed = true,
              onValidationError: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Select Image'), findsOneWidget);
      expect(
        find.text('Image exceeds the 5 MB maximum size limit.'),
        findsOneWidget,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MarketplaceImagePicker(
              label: 'Material Image',
              selectedImage: selected,
              onImageSelected: (_) {},
              onImageRemoved: () => removed = true,
              onValidationError: (_) {},
            ),
          ),
        ),
      );

      expect(find.text('Replace Image'), findsOneWidget);
      expect(find.text('Remove'), findsOneWidget);
      expect(find.textContaining('cement.png'), findsOneWidget);

      await tester.tap(find.text('Remove'));
      expect(removed, isTrue);
    });
  });
}
