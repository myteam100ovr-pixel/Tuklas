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
      path: file.path,
    );
  }

  final path = file.path;
  final stream =
      file.readStream ??
      (!kIsWeb && path != null && path.isNotEmpty
          ? file.xFile.openRead()
          : null);
  if (stream == null) return null;

  final bytes = await readBytesWithinLimit(stream, maximumBytes: maximumBytes);
  if (bytes.isEmpty) return null;

  return PlatformFile(
    name: file.name,
    size: bytes.length,
    bytes: bytes,
    path: file.path,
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
