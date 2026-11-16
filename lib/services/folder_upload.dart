import 'folder_upload_stub.dart'
    if (dart.library.io) 'folder_upload_io.dart'
    if (dart.library.js_interop) 'folder_upload_web.dart'
    as implementation;

import 'upload_types.dart';

Future<List<PickedUpload>> pickUploadFolder() {
  return implementation.pickUploadFolder();
}
