@TestOn('browser')
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:ai_product_publisher/services/media/material_ingest.dart';

void main() {
  test('loads the browser material ingestion implementation', () async {
    expect(materialIngestSupported, isTrue);

    final stream = watchMaterialDropOrPaste();
    expect(stream.isBroadcast, isTrue);

    final subscription = stream.listen((_) {});
    await subscription.cancel();
  });
}
