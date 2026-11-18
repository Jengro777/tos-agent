abstract final class AppVersion {
  static const value = String.fromEnvironment(
    'APP_VERSION',
    defaultValue: 'dev',
  );

  static bool isComparable(String version) => _parse(version) != null;

  static bool isNewer({required String candidate, required String current}) {
    final candidateVersion = _parse(candidate);
    final currentVersion = _parse(current);
    if (candidateVersion == null || currentVersion == null) return false;
    return _compare(candidateVersion, currentVersion) > 0;
  }

  static _Version? _parse(String rawVersion) {
    var value = rawVersion.trim();
    if (value.startsWith('v') || value.startsWith('V')) {
      value = value.substring(1);
    }
    value = value.split('+').first;

    final separator = value.indexOf('-');
    final core = separator < 0 ? value : value.substring(0, separator);
    final prerelease = separator < 0
        ? const <String>[]
        : value.substring(separator + 1).split('.');
    final segments = core.split('.');
    if (segments.isEmpty ||
        segments.any((segment) => !RegExp(r'^\d+$').hasMatch(segment))) {
      return null;
    }

    return _Version(
      numbers: segments.map(int.parse).toList(growable: false),
      prerelease: prerelease.where((part) => part.isNotEmpty).toList(),
    );
  }

  static int _compare(_Version left, _Version right) {
    final length = left.numbers.length > right.numbers.length
        ? left.numbers.length
        : right.numbers.length;
    for (var index = 0; index < length; index++) {
      final leftPart = index < left.numbers.length ? left.numbers[index] : 0;
      final rightPart = index < right.numbers.length ? right.numbers[index] : 0;
      if (leftPart != rightPart) return leftPart.compareTo(rightPart);
    }

    if (left.prerelease.isEmpty && right.prerelease.isEmpty) return 0;
    if (left.prerelease.isEmpty) return 1;
    if (right.prerelease.isEmpty) return -1;

    final prereleaseLength = left.prerelease.length > right.prerelease.length
        ? left.prerelease.length
        : right.prerelease.length;
    for (var index = 0; index < prereleaseLength; index++) {
      if (index >= left.prerelease.length) return -1;
      if (index >= right.prerelease.length) return 1;

      final leftPart = left.prerelease[index];
      final rightPart = right.prerelease[index];
      if (leftPart == rightPart) continue;

      final leftNumber = int.tryParse(leftPart);
      final rightNumber = int.tryParse(rightPart);
      if (leftNumber != null && rightNumber != null) {
        return leftNumber.compareTo(rightNumber);
      }
      if (leftNumber != null) return -1;
      if (rightNumber != null) return 1;
      return leftPart.compareTo(rightPart);
    }
    return 0;
  }
}

class _Version {
  const _Version({required this.numbers, required this.prerelease});

  final List<int> numbers;
  final List<String> prerelease;
}
