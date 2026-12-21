import 'dart:math';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shilphub/core/errors/app_exception.dart';

/// Selected and validated image payload ready for byte-based upload.
///
/// Uses [Uint8List] with zero `dart:io` dependency so it works identically on
/// Flutter Web and Android.
class ValidatedImageFile {
  const ValidatedImageFile({
    required this.bytes,
    required this.mimeType,
    required this.extension,
    required this.fileName,
  });

  final Uint8List bytes;
  final String mimeType;
  final String extension;
  final String fileName;

  int get sizeBytes => bytes.length;
}

/// Result returned after uploading a marketplace image to Supabase Storage.
class StorageUploadResult {
  const StorageUploadResult({
    required this.bucket,
    required this.objectPath,
    required this.publicUrl,
    required this.mimeType,
  });

  final String bucket;
  final String objectPath;
  final String publicUrl;
  final String mimeType;
}

/// Reusable, cross-platform Supabase Storage service for ShilpHub marketplace
/// images (`material-images` and `equipment-images`).
///
/// Security invariants:
/// - Matches Migration 011 limits: 5,242,880 bytes (5 MiB), JPEG/PNG/WebP only.
/// - Validates actual file header magic bytes, never trusting extensions alone.
/// - Uses authenticated user's UUID as the top-level folder prefix.
/// - Never overwrites existing objects (`upsert: false`).
/// - Never uses service-role/secret keys.
/// - Refuses to delete external URLs or paths outside the caller's own folder.
class MarketplaceStorageService {
  MarketplaceStorageService(this._client);

  static const String materialImagesBucket = 'material-images';
  static const String equipmentImagesBucket = 'equipment-images';
  static const int maxImageSizeBytes = 5 * 1024 * 1024; // 5 MiB (5,242,880 B)

  static const Set<String> allowedBuckets = {
    materialImagesBucket,
    equipmentImagesBucket,
  };

  static const Set<String> allowedMimeTypes = {
    'image/jpeg',
    'image/png',
    'image/webp',
  };

  static final Random _random = Random.secure();

  final SupabaseClient? _client;

  /// Detects a supported image MIME type by inspecting magic-byte signatures.
  /// Returns `null` if the bytes do not match JPEG, PNG, or WebP.
  static String? detectImageMimeType(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'image/jpeg';
    }

    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return 'image/png';
    }

    if (bytes.length >= 12 &&
        bytes[0] == 0x52 && // R
        bytes[1] == 0x49 && // I
        bytes[2] == 0x46 && // F
        bytes[3] == 0x46 && // F
        bytes[8] == 0x57 && // W
        bytes[9] == 0x45 && // E
        bytes[10] == 0x42 && // B
        bytes[11] == 0x50) {
      return 'image/webp';
    }

    return null;
  }

  static String extensionForMime(String mimeType) {
    switch (mimeType) {
      case 'image/jpeg':
        return 'jpg';
      case 'image/png':
        return 'png';
      case 'image/webp':
        return 'webp';
      default:
        throw const ValidationException('Unsupported image format.');
    }
  }

  /// Validates raw image bytes against size and magic-byte signature rules.
  static ValidatedImageFile validateImageBytes({
    required Uint8List bytes,
    required String originalFileName,
  }) {
    if (bytes.isEmpty) {
      throw const ValidationException(
        'Selected file is empty. Please choose a valid JPEG, PNG, or WebP image.',
      );
    }

    if (bytes.length > maxImageSizeBytes) {
      throw const ValidationException(
        'Image exceeds the 5 MB maximum size limit.',
      );
    }

    final mime = detectImageMimeType(bytes);
    if (mime == null || !allowedMimeTypes.contains(mime)) {
      throw const ValidationException(
        'Unsupported or invalid image file. Only genuine JPEG, PNG, and WebP images are allowed.',
      );
    }

    return ValidatedImageFile(
      bytes: bytes,
      mimeType: mime,
      extension: extensionForMime(mime),
      fileName: originalFileName.trim().isEmpty
          ? 'image.${extensionForMime(mime)}'
          : originalFileName.trim(),
    );
  }

  /// Builds a unique object path strictly scoped under [ownerUserId].
  static String buildObjectPath({
    required String ownerUserId,
    required String extension,
    DateTime? now,
  }) {
    final uid = ownerUserId.trim();
    if (uid.isEmpty || uid.contains('/') || uid.contains('\\') || uid == '..') {
      throw const UnauthorizedException('Authenticated user ID is invalid.');
    }
    final cleanExt = extension.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (cleanExt.isEmpty) {
      throw const ValidationException('Invalid image file extension.');
    }
    final ts = (now ?? DateTime.now().toUtc()).microsecondsSinceEpoch;
    final nonce = List<String>.generate(
      4,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    return '$uid/${ts}_$nonce.$cleanExt';
  }

  /// Extracts an object path from a public Supabase Storage URL ONLY when it
  /// belongs to [bucket] and starts with [ownerUserId]/.
  static String? extractOwnedObjectPath({
    required String imageUrl,
    required String bucket,
    required String ownerUserId,
    String? expectedStorageHost,
  }) {
    final trimmed = imageUrl.trim();
    if (trimmed.isEmpty) return null;

    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return null;
    }

    if (expectedStorageHost != null &&
        expectedStorageHost.isNotEmpty &&
        uri.host.toLowerCase() != expectedStorageHost.toLowerCase()) {
      return null;
    }

    final marker = '/storage/v1/object/public/$bucket/';
    final idx = uri.path.indexOf(marker);
    if (idx < 0) return null;

    final objectPath = Uri.decodeComponent(uri.path.substring(idx + marker.length));
    if (objectPath.isEmpty ||
        objectPath.contains('..') ||
        objectPath.startsWith('/')) {
      return null;
    }

    final segments = objectPath.split('/');
    if (segments.length < 2 || segments.first != ownerUserId) {
      return null;
    }
    return objectPath;
  }

  Future<StorageUploadResult> uploadMarketplaceImage({
    required String bucket,
    required ValidatedImageFile image,
  }) async {
    final client = _client;
    if (client == null) {
      throw const BackendNotConnectedException(
        'Connect Supabase before uploading images.',
      );
    }

    if (!allowedBuckets.contains(bucket)) {
      throw const ValidationException('Invalid storage bucket requested.');
    }

    final user = client.auth.currentUser;
    if (user == null || user.id.isEmpty) {
      throw const UnauthorizedException(
        'You must be signed in with an active account to upload images.',
      );
    }

    // Re-validate immediately before upload.
    final validated = validateImageBytes(
      bytes: image.bytes,
      originalFileName: image.fileName,
    );

    final objectPath = buildObjectPath(
      ownerUserId: user.id,
      extension: validated.extension,
    );

    try {
      await client.storage.from(bucket).uploadBinary(
            objectPath,
            validated.bytes,
            fileOptions: FileOptions(
              contentType: validated.mimeType,
              upsert: false,
            ),
          );
      final publicUrl = client.storage.from(bucket).getPublicUrl(objectPath);
      return StorageUploadResult(
        bucket: bucket,
        objectPath: objectPath,
        publicUrl: publicUrl,
        mimeType: validated.mimeType,
      );
    } on StorageException catch (error) {
      throw _mapStorageError(error);
    } catch (error) {
      if (error is AppException) rethrow;
      throw AppException('Image upload failed: $error');
    }
  }

  /// Best-effort deletion of a newly uploaded orphan object owned by the
  /// authenticated user. Returns `null` on success or a non-sensitive error
  /// message if cleanup failed.
  Future<String?> tryDeleteOwnObject({
    required String bucket,
    required String objectPath,
  }) async {
    final client = _client;
    if (client == null || !allowedBuckets.contains(bucket)) {
      return 'Storage client unavailable for cleanup.';
    }
    final user = client.auth.currentUser;
    if (user == null || !objectPath.startsWith('${user.id}/')) {
      return 'Refused to delete image outside the authenticated user folder.';
    }

    try {
      await client.storage.from(bucket).remove([objectPath]);
      return null;
    } on StorageException catch (error) {
      return _mapStorageError(error).message;
    } catch (_) {
      return 'Unable to remove orphaned uploaded image.';
    }
  }

  /// Best-effort deletion using a public URL. Safely ignores external URLs,
  /// malformed URLs, and paths outside the current user's folder.
  Future<String?> tryDeleteOwnImageByUrl({
    required String bucket,
    required String imageUrl,
  }) async {
    final client = _client;
    if (client == null || !allowedBuckets.contains(bucket)) {
      return null;
    }
    final user = client.auth.currentUser;
    if (user == null) return null;

    final storageHost = Uri.tryParse(client.storage.url)?.host;
    final objectPath = extractOwnedObjectPath(
      imageUrl: imageUrl,
      bucket: bucket,
      ownerUserId: user.id,
      expectedStorageHost: storageHost,
    );
    if (objectPath == null) return null;

    return tryDeleteOwnObject(bucket: bucket, objectPath: objectPath);
  }

  AppException _mapStorageError(StorageException error) {
    final status = error.statusCode;
    final msg = error.message.toLowerCase();
    if (status == '401' || status == '403' || msg.contains('row-level security') || msg.contains('policy')) {
      return const UnauthorizedException(
        'Upload denied. Verify your account is active and has the required role for this listing.',
      );
    }
    if (status == '413' || msg.contains('payload too large') || msg.contains('exceeded the maximum allowed size')) {
      return const ValidationException(
        'Image exceeds the 5 MB maximum size limit.',
      );
    }
    if (status == '415' || msg.contains('mime type')) {
      return const ValidationException(
        'Unsupported image type. Allowed formats: JPEG, PNG, WebP.',
      );
    }
    return AppException(
      'Image storage error: ${error.message}',
      code: 'storage_error',
    );
  }
}
