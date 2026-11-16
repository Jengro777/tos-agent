// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:async';
import 'dart:html' as html;

import 'upload_types.dart';

Stream<List<PickedUpload>> watchMaterialDropOrPaste() {
  late StreamController<List<PickedUpload>> controller;
  StreamSubscription<html.Event>? dragOverSubscription;
  StreamSubscription<html.Event>? dropSubscription;
  StreamSubscription<html.Event>? pasteSubscription;

  Future<void> emitFiles(Iterable<html.File> files) async {
    if (files.isEmpty || controller.isClosed) return;
    final picked = <PickedUpload>[];
    for (final file in files) {
      picked.add(await _toPickedUpload(file));
    }
    if (!controller.isClosed) controller.add(picked);
  }

  void start() {
    dragOverSubscription = html.document.onDragOver.listen((event) {
      event.preventDefault();
    });
    dropSubscription = html.document.onDrop.listen((event) {
      event.preventDefault();
      final files = event.dataTransfer.files;
      if (files == null) return;
      if (files.isNotEmpty) emitFiles(files);
    });
    pasteSubscription = html.document.onPaste.listen((event) {
      final clipboard = event.clipboardData;
      if (clipboard == null) return;
      final files = clipboard.files;
      if (files == null) return;
      final images = <html.File>[];
      for (final file in files) {
        if (file.type.startsWith('image/')) {
          images.add(file);
        }
      }
      if (images.isNotEmpty) {
        event.preventDefault();
        emitFiles(images);
      }
    });
  }

  Future<void> stop() async {
    await dragOverSubscription?.cancel();
    await dropSubscription?.cancel();
    await pasteSubscription?.cancel();
  }

  controller = StreamController<List<PickedUpload>>.broadcast(
    onListen: start,
    onCancel: stop,
  );
  return controller.stream;
}

Future<PickedUpload> _toPickedUpload(html.File file) async {
  final type = file.type.toLowerCase();
  final name = file.name.toLowerCase();
  final kind = switch (type) {
    final value when value.startsWith('image/') => UploadKind.image,
    final value
        when value.contains('spreadsheet') ||
            value.contains('excel') ||
            value == 'text/csv' =>
      UploadKind.table,
    final value when value.startsWith('video/') => UploadKind.video,
    final value when value == 'application/pdf' => UploadKind.document,
    _
        when name.endsWith('.xlsx') ||
            name.endsWith('.xls') ||
            name.endsWith('.csv') =>
      UploadKind.table,
    _
        when name.endsWith('.jpg') ||
            name.endsWith('.jpeg') ||
            name.endsWith('.png') ||
            name.endsWith('.webp') ||
            name.endsWith('.gif') =>
      UploadKind.image,
    _ when name.endsWith('.pdf') => UploadKind.document,
    _
        when name.endsWith('.mp4') ||
            name.endsWith('.mov') ||
            name.endsWith('.avi') ||
            name.endsWith('.rmvb') =>
      UploadKind.video,
    _ => UploadKind.other,
  };

  String? previewUrl;
  if (kind == UploadKind.image) {
    previewUrl = await _readDataUrl(file);
  }
  return PickedUpload(
    name: file.name,
    size: file.size,
    kind: kind,
    previewUrl: previewUrl,
  );
}

Future<String> _readDataUrl(html.File file) {
  final completer = Completer<String>();
  final reader = html.FileReader();
  reader.onLoad.listen((_) {
    final result = reader.result;
    completer.complete(result is String ? result : '');
  });
  reader.onError.listen((_) => completer.complete(''));
  reader.readAsDataUrl(file);
  return completer.future;
}
