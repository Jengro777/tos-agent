import 'dart:io';

import 'package:file_selector/file_selector.dart';

import 'file_upload.dart';
import 'upload_types.dart';

Future<List<PickedUpload>> pickUploadFolder() async {
  final path = await getDirectoryPath(confirmButtonText: '添加文件夹');
  if (path == null || path.isEmpty) return const [];
  final directory = Directory(path);
  if (!await directory.exists()) return const [];

  final uploads = <PickedUpload>[];
  await for (final entity in directory.list(
    recursive: true,
    followLinks: false,
  )) {
    if (entity is! File) continue;
    final name = entity.path
        .substring(path.length)
        .replaceFirst(RegExp(r'^[/\\]+'), '');
    final kind = uploadKindForName(name);
    uploads.add(
      PickedUpload(
        name: name,
        size: await entity.length(),
        kind: kind,
        bytes: kind == UploadKind.image || isTextUploadName(name)
            ? await entity.readAsBytes()
            : null,
      ),
    );
  }
  return uploads;
}
