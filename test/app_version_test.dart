import 'package:ai_product_publisher/app_version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('compares numeric version segments instead of strings', () {
    expect(AppVersion.isNewer(candidate: '0.1.12', current: '0.1.11'), isTrue);
    expect(AppVersion.isNewer(candidate: '0.2.0', current: '0.1.99'), isTrue);
    expect(AppVersion.isNewer(candidate: '1.10.0', current: '1.9.0'), isTrue);
    expect(AppVersion.isNewer(candidate: '1.9.0', current: '1.10.0'), isFalse);
  });

  test('supports release tags, build metadata, and prereleases', () {
    expect(AppVersion.isNewer(candidate: 'v1.2.3', current: '1.2.2'), isTrue);
    expect(
      AppVersion.isNewer(candidate: '1.2.3+42', current: '1.2.3+41'),
      isFalse,
    );
    expect(
      AppVersion.isNewer(candidate: '1.2.3', current: '1.2.3-beta.2'),
      isTrue,
    );
    expect(
      AppVersion.isNewer(candidate: '1.2.3-beta.10', current: '1.2.3-beta.2'),
      isTrue,
    );
  });

  test('ignores versions that cannot be compared safely', () {
    expect(AppVersion.isComparable('dev'), isFalse);
    expect(AppVersion.isComparable('latest'), isFalse);
    expect(AppVersion.isNewer(candidate: '1.2.3', current: 'dev'), isFalse);
  });
}
