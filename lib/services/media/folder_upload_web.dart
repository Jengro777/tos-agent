import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'file_upload.dart';
import 'upload_types.dart';

Future<List<PickedUpload>> pickUploadFolder() {
  final completer = Completer<List<PickedUpload>>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..multiple = true
    ..webkitdirectory = true;

  input.addEventListener(
    'change',
    ((web.Event _) {
      unawaited(_readFolder(input, completer));
    }).toJS,
  );
  input.addEventListener(
    'cancel',
    ((web.Event _) {
      if (!completer.isCompleted) completer.complete(const []);
    }).toJS,
  );
  input.click();
  return completer.future;
}

Future<void> _readFolder(
  web.HTMLInputElement input,
  Completer<List<PickedUpload>> completer,
) async {
  try {
    final files = input.files;
    if (files == null || files.length == 0) {
      completer.complete(const []);
      return;
    }

    final uploads = <PickedUpload>[];
    for (var index = 0; index < files.length; index++) {
      final file = files.item(index);
      if (file == null) continue;
      final relativePath = file.webkitRelativePath;
      final name = relativePath.isEmpty ? file.name : relativePath;
      final kind = uploadKindForName(name);
      Uint8List? bytes;
      if (kind == UploadKind.image || isTextUploadName(name)) {
        final buffer = await file.arrayBuffer().toDart;
        bytes = Uint8List.view(buffer.toDart);
      }
      uploads.add(
        PickedUpload(name: name, size: file.size, kind: kind, bytes: bytes),
      );
    }
    completer.complete(uploads);
  } on Object catch (error, stackTrace) {
    completer.completeError(error, stackTrace);
  }
}
