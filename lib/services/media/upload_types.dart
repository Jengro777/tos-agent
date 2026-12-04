import 'dart:typed_data';

class PickedUpload {
  const PickedUpload({
    required this.name,
    required this.size,
    required this.kind,
    this.previewUrl,
    this.bytes,
  });

  final String name;
  final int size;
  final UploadKind kind;
  final String? previewUrl;
  final Uint8List? bytes;

  bool get isImage => kind == UploadKind.image;
  bool get isTable => kind == UploadKind.table;
  bool get isDocument => kind == UploadKind.document;
  bool get isVideo => kind == UploadKind.video;
}

enum UploadKind { image, table, document, video, other }
