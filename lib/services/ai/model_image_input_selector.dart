import 'dart:convert';
import 'dart:math' as math;

class ModelImageInputSelection {
  const ModelImageInputSelection({
    required this.images,
    required this.totalCount,
    required this.modelLimit,
  });

  final List<String> images;
  final int totalCount;
  final int modelLimit;

  int get omittedCount => totalCount - images.length;
}

/// Selects an evenly distributed subset that fits the active model request.
///
/// Keeping the first and last images preserves the likely cover image and the
/// final gallery item, while the remaining slots sample intermediate views.
ModelImageInputSelection selectModelImageInputs({
  required List<String> images,
  required int maxImages,
  int maxJsonBytes = 10 * 1024 * 1024,
}) {
  final unique = images.toSet().toList(growable: false);
  if (unique.isEmpty || maxImages <= 0) {
    return ModelImageInputSelection(
      images: const [],
      totalCount: unique.length,
      modelLimit: maxImages,
    );
  }

  final targetCount = math.min(unique.length, maxImages);
  final candidateIndices = <int>[];
  for (var index = 0; index < targetCount; index++) {
    final sourceIndex = targetCount == 1
        ? 0
        : (index * (unique.length - 1) / (targetCount - 1)).round();
    if (!candidateIndices.contains(sourceIndex)) {
      candidateIndices.add(sourceIndex);
    }
  }
  for (var index = 0; index < unique.length; index++) {
    if (candidateIndices.length >= targetCount) break;
    if (!candidateIndices.contains(index)) candidateIndices.add(index);
  }

  final selectedIndices = <int>[];
  var encodedBytes = 2;
  for (final index in candidateIndices) {
    final imageBytes = utf8.encode(jsonEncode(unique[index])).length + 1;
    if (encodedBytes + imageBytes > maxJsonBytes) continue;
    selectedIndices.add(index);
    encodedBytes += imageBytes;
  }

  selectedIndices.sort();
  return ModelImageInputSelection(
    images: List.unmodifiable([
      for (final index in selectedIndices) unique[index],
    ]),
    totalCount: unique.length,
    modelLimit: maxImages,
  );
}
