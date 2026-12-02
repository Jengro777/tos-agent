import 'package:file_selector/file_selector.dart';

import 'upload_types.dart';

Future<List<PickedUpload>> pickUploadFiles({
  bool imagesOnly = false,
  bool allowTables = false,
  bool allowDocuments = false,
  bool allowVideo = false,
}) async {
  final typeGroups = <XTypeGroup>[];
  if (imagesOnly) {
    typeGroups.add(_imageGroup);
  } else if (allowVideo) {
    typeGroups.add(_videoGroup);
  } else if (allowDocuments) {
    typeGroups.add(_certificateGroup);
  } else if (allowTables) {
    typeGroups.add(_materialGroup);
  } else {
    typeGroups.add(const XTypeGroup(label: 'All files'));
  }

  final files = await openFiles(acceptedTypeGroups: typeGroups);
  final picked = <PickedUpload>[];
  for (final file in files) {
    final kind = uploadKindForName(file.name);
    picked.add(
      PickedUpload(
        name: file.name,
        size: await file.length(),
        kind: kind,
        bytes:
            kind == UploadKind.image ||
                kind == UploadKind.video ||
                isTextUploadName(file.name)
            ? await file.readAsBytes()
            : null,
      ),
    );
  }
  return picked;
}

bool isTextUploadName(String name) => const [
  'txt',
  'csv',
  'tsv',
  'json',
  'html',
  'htm',
  'md',
].contains(name.split('.').last.toLowerCase());

UploadKind uploadKindForName(String name) {
  final lower = name.toLowerCase();
  if (lower.endsWith('.jpg') ||
      lower.endsWith('.jpeg') ||
      lower.endsWith('.png') ||
      lower.endsWith('.webp') ||
      lower.endsWith('.gif')) {
    return UploadKind.image;
  }
  if (lower.endsWith('.xlsx') ||
      lower.endsWith('.xls') ||
      lower.endsWith('.csv')) {
    return UploadKind.table;
  }
  if (lower.endsWith('.pdf')) return UploadKind.document;
  if (lower.endsWith('.mp4') ||
      lower.endsWith('.mov') ||
      lower.endsWith('.avi') ||
      lower.endsWith('.rmvb')) {
    return UploadKind.video;
  }
  return UploadKind.other;
}

const _imageGroup = XTypeGroup(
  label: 'Images',
  extensions: ['jpg', 'jpeg', 'png', 'webp', 'gif'],
  mimeTypes: ['image/jpeg', 'image/png', 'image/webp', 'image/gif'],
  uniformTypeIdentifiers: ['public.image'],
  webWildCards: ['image/*'],
);

const _videoGroup = XTypeGroup(
  label: 'Videos',
  extensions: ['mp4', 'mov', 'avi', 'rmvb'],
  mimeTypes: ['video/mp4', 'video/quicktime'],
  uniformTypeIdentifiers: ['public.movie'],
  webWildCards: ['video/*'],
);

const _certificateGroup = XTypeGroup(
  label: 'Certificates',
  extensions: ['jpg', 'jpeg', 'png', 'pdf'],
  mimeTypes: ['image/jpeg', 'image/png', 'application/pdf'],
  uniformTypeIdentifiers: ['public.image', 'com.adobe.pdf'],
  webWildCards: ['image/*', 'application/pdf'],
);

const _materialGroup = XTypeGroup(
  label: 'Product materials',
  extensions: [
    'jpg',
    'jpeg',
    'png',
    'webp',
    'mp4',
    'mov',
    'avi',
    'rmvb',
    'xlsx',
    'xls',
    'csv',
    'txt',
    'html',
    'json',
    'md',
    'tsv',
  ],
  mimeTypes: [
    'image/jpeg',
    'image/png',
    'image/webp',
    'video/mp4',
    'video/quicktime',
    'video/x-msvideo',
    'application/vnd.ms-excel',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'text/csv',
    'text/plain',
    'text/html',
    'application/json',
  ],
  uniformTypeIdentifiers: [
    'public.image',
    'public.movie',
    'public.comma-separated-values-text',
  ],
  webWildCards: [
    'image/*',
    'video/*',
    '.xlsx',
    '.xls',
    '.csv',
    '.txt',
    '.html',
    '.json',
    '.md',
    '.tsv',
  ],
);
