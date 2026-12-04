import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tuklas_mobile/picked_file_loader.dart';

void main() {
  group('loadPickedFile', () {
    test(
      'loads streamed bytes when the picker does not preload file data',
      () async {
        final file = PlatformFile(
          name: 'resume.pdf',
          size: 3,
          readStream: Stream.value(Uint8List.fromList([1, 2, 3])),
        );

        final loadedFile = await loadPickedFile(file, maximumBytes: 3);

        expect(loadedFile?.bytes, orderedEquals([1, 2, 3]));
        expect(loadedFile?.size, 3);
      },
    );

    test('rejects a file over the limit before reading its stream', () async {
      var streamStarted = false;

      Stream<List<int>> fileStream() async* {
        streamStarted = true;
        yield Uint8List.fromList([1, 2, 3, 4]);
      }

      final file = PlatformFile(
        name: 'large.pdf',
        size: 4,
        readStream: fileStream(),
      );

      await expectLater(
        loadPickedFile(file, maximumBytes: 3),
        throwsA(isA<PickedFileTooLargeException>()),
      );
      expect(streamStarted, isFalse);
    });

    test(
      'falls back to the stream when a picker cache path is unavailable',
      () async {
        final file = PlatformFile(
          name: 'resume.docx',
          path: 'missing-picker-cache/resume.docx',
          size: 3,
          readStream: Stream.value(Uint8List.fromList([1, 2, 3])),
        );

        final loadedFile = await loadPickedFile(file, maximumBytes: 3);

        expect(loadedFile?.bytes, orderedEquals([1, 2, 3]));
      },
    );

    test('rejects streamed bytes that exceed the limit', () async {
      final file = PlatformFile(
        name: 'unknown-size.pdf',
        size: 0,
        readStream: Stream.fromIterable([
          Uint8List.fromList([1, 2]),
          Uint8List.fromList([3, 4]),
        ]),
      );

      await expectLater(
        loadPickedFile(file, maximumBytes: 3),
        throwsA(isA<PickedFileTooLargeException>()),
      );
    });
  });
}
