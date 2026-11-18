import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'upload_types.dart';

const materialIngestSupported = true;

Stream<List<PickedUpload>> watchMaterialDropOrPaste() {
  late final StreamController<List<PickedUpload>> controller;
  StreamSubscription<web.DragEvent>? dragOverSubscription;
  StreamSubscription<web.DragEvent>? dropSubscription;
  StreamSubscription<web.ClipboardEvent>? pasteSubscription;

  Future<void> emitFiles(Iterable<web.File> files) async {
    if (files.isEmpty || controller.isClosed) return;
    final picked = <PickedUpload>[];
    for (final file in files) {
      picked.add(await _toPickedUpload(file));
    }
    if (!controller.isClosed) controller.add(picked);
  }

  void start() {
    dragOverSubscription =
        const web.EventStreamProvider<web.DragEvent>('dragover')
            .forTarget(web.document)
            .listen((event) {
              event.preventDefault();
            });
    dropSubscription = const web.EventStreamProvider<web.DragEvent>('drop')
        .forTarget(web.document)
        .listen((event) {
          event.preventDefault();
          final files = event.dataTransfer?.files;
          if (files == null || files.length == 0) return;
          unawaited(emitFiles(_filesFromList(files)));
        });
    pasteSubscription = web.EventStreamProviders.pasteEvent
        .forTarget(web.document)
        .listen((event) {
          final clipboard = event.clipboardData;
          if (clipboard == null) return;
          final files = clipboard.files;
          if (files.length == 0) return;
          final images = <web.File>[];
          for (final file in _filesFromList(files)) {
            if (file.type.startsWith('image/')) {
              images.add(file);
            }
          }
          if (images.isNotEmpty) {
            event.preventDefault();
            unawaited(emitFiles(images));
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

Iterable<web.File> _filesFromList(web.FileList files) sync* {
  for (var index = 0; index < files.length; index++) {
    final file = files.item(index);
    if (file != null) yield file;
  }
}

Future<PickedUpload> _toPickedUpload(web.File file) async {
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

Future<String> _readDataUrl(web.File file) {
  final completer = Completer<String>();
  final reader = web.FileReader();
  late final StreamSubscription<web.Event> loadSubscription;
  late final StreamSubscription<web.Event> errorSubscription;

  void complete(String value) {
    if (!completer.isCompleted) completer.complete(value);
    unawaited(loadSubscription.cancel());
    unawaited(errorSubscription.cancel());
  }

  loadSubscription = web.EventStreamProviders.loadEvent
      .forTarget(reader)
      .listen((_) {
        complete(switch (reader.result?.dartify()) {
          final String value => value,
          _ => '',
        });
      });
  errorSubscription = web.EventStreamProviders.errorEvent
      .forTarget(reader)
      .listen((_) => complete(''));
  reader.readAsDataURL(file);
  return completer.future;
}
