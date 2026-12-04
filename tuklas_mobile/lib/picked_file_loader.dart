import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

class PickedFileTooLargeException implements Exception {
  const PickedFileTooLargeException();
}

Future<PlatformFile?> loadPickedFile(
  PlatformFile file, {
  required int maximumBytes,
}) async {
  if (file.size > maximumBytes) {
    throw const PickedFileTooLargeException();
  }

  final existingBytes = file.bytes;
  if (existingBytes != null) {
    if (existingBytes.length > maximumBytes) {
      throw const PickedFileTooLargeException();
    }
    if (existingBytes.isEmpty) return null;

    return PlatformFile(
      name: file.name,
      size: existingBytes.length,
      bytes: existingBytes,
      path: kIsWeb ? null : file.path,
    );
  }

  final path = kIsWeb ? null : file.path;
  final pathAvailable = path != null && path.isNotEmpty;
  Uint8List bytes;
  if (pathAvailable) {
    try {
      bytes = await readBytesWithinLimit(
        file.xFile.openRead(),
        maximumBytes: maximumBytes,
      );
    } on PickedFileTooLargeException {
      rethrow;
    } catch (_) {
      if (file.readStream == null) rethrow;
      bytes = Uint8List(0);
    }
    if (bytes.isEmpty && file.readStream != null) {
      bytes = await readBytesWithinLimit(
        file.readStream!,
        maximumBytes: maximumBytes,
      );
    }
  } else {
    if (file.readStream == null) return null;
    bytes = await readBytesWithinLimit(
      file.readStream!,
      maximumBytes: maximumBytes,
    );
  }
  if (bytes.isEmpty) return null;

  return PlatformFile(
    name: file.name,
    size: bytes.length,
    bytes: bytes,
    path: path,
  );
}

Future<Uint8List> readBytesWithinLimit(
  Stream<List<int>> stream, {
  required int maximumBytes,
}) async {
  final builder = BytesBuilder(copy: false);
  var totalBytes = 0;

  await for (final chunk in stream) {
    if (chunk.length > maximumBytes - totalBytes) {
      throw const PickedFileTooLargeException();
    }

    totalBytes += chunk.length;
    builder.add(chunk);
  }

  return builder.takeBytes();
}
