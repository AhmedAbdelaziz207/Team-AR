import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/food_scanner/models/food_scan_enums.dart';

/// Prepared image payload ready for deduplicated Edge Function upload.
class PreparedScanImage {
  final Uint8List bytes;
  final String base64Data;
  final String sha256Hash;
  final int originalBytes;
  final int compressedBytes;

  const PreparedScanImage({
    required this.bytes,
    required this.base64Data,
    required this.sha256Hash,
    required this.originalBytes,
    required this.compressedBytes,
  });
}

class ImageQualityException implements Exception {
  final String message;
  const ImageQualityException(this.message);

  @override
  String toString() => message;
}

/// On-device pre-gate validating image integrity, applying mode-adaptive
/// compression to save ~40% Vision AI tokens, and hashing for SHA-256 caching.
class ImageQualityPrecheckService {
  ImageQualityPrecheckService._();

  static const int _minValidBytes = 3 * 1024; // 3 KB (guards blank/corrupt files)
  static const int _maxRawBytes = 18 * 1024 * 1024; // 18 MB hard ceiling
  static const int maxUploadBase64Length = 4100000; // Synced under Edge 4.2M cap

  static bool isBase64WithinBudget(int base64Length) =>
      base64Length > 0 && base64Length <= maxUploadBase64Length;

  static Future<PreparedScanImage> prepareForUpload(
    File imageFile, {
    required ScanMode scanMode,
  }) async {
    if (!await imageFile.exists()) {
      throw ImageQualityException(
        safeTr(
          'foodScanner.imageNotFound',
          fallback: 'تعذر العثور على الصورة المحددة',
        ),
      );
    }

    final rawLength = await imageFile.length();
    if (rawLength < _minValidBytes) {
      throw ImageQualityException(
        safeTr(
          'foodScanner.imageTooSmall',
          fallback: 'الصورة غير واضحة أو فارغة، يرجى التقاط صورة أوضح للوجبة',
        ),
      );
    }
    if (rawLength > _maxRawBytes) {
      throw ImageQualityException(
        safeTr(
          'foodScanner.imageTooLarge',
          fallback: 'حجم الصورة كبير جداً، يرجى اختيار صورة أصغر',
        ),
      );
    }

    Uint8List compressed = await _compressAdaptive(imageFile, scanMode);
    if (compressed.length > 2900000) {
      compressed = await _compressAt(imageFile, maxDim: 768, quality: 62, fallback: compressed);
    }
    if (compressed.length < 1500) {
      throw ImageQualityException(
        safeTr(
          'foodScanner.imageTooSmall',
          fallback: 'الصورة غير واضحة أو فارغة، يرجى التقاط صورة أوضح للوجبة',
        ),
      );
    }

    final hash = sha256.convert(compressed).toString();
    final base64Str = base64Encode(compressed);
    if (!isBase64WithinBudget(base64Str.length)) {
      throw ImageQualityException(
        safeTr(
          'foodScanner.imageTooLarge',
          fallback: 'حجم الصورة كبير جداً، يرجى اختيار صورة أصغر',
        ),
      );
    }

    return PreparedScanImage(
      bytes: compressed,
      base64Data: base64Str,
      sha256Hash: hash,
      originalBytes: rawLength,
      compressedBytes: compressed.length,
    );
  }

  /// Mode-adaptive compression:
  /// - `plate`: 896px @ q74 (~40% fewer image tokens while keeping food textures sharp)
  /// - `water`: 896px @ q76 (preserves fill line and bottle text)
  /// - `label`: 1280px @ q82 (preserves crisp small Nutrition Facts numerals)
  static Future<Uint8List> _compressAdaptive(File file, ScanMode mode) async {
    final (int maxDim, int quality) = switch (mode) {
      ScanMode.label => (1280, 82),
      ScanMode.water => (896, 76),
      ScanMode.plate => (896, 74),
    };
    return _compressAt(file, maxDim: maxDim, quality: quality);
  }

  static Future<Uint8List> _compressAt(
    File file, {
    required int maxDim,
    required int quality,
    Uint8List? fallback,
  }) async {
    try {
      final result = await FlutterImageCompress.compressWithFile(
        file.absolute.path,
        minWidth: maxDim,
        minHeight: maxDim,
        quality: quality,
        format: CompressFormat.jpeg,
      );
      if (result != null && result.isNotEmpty) {
        return result;
      }
    } catch (e) {
      log('ImageQualityPrecheckService adaptive compress fallback: $e');
    }
    return fallback ?? file.readAsBytes();
  }
}
