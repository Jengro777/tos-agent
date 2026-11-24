String? geminiResponseText(Map<String, dynamic> result) {
  final candidates = result['candidates'];
  if (candidates is! List || candidates.isEmpty) return null;
  for (final candidate in candidates) {
    if (candidate is! Map) continue;
    final content = candidate['content'];
    if (content is! Map) continue;
    final parts = content['parts'];
    if (parts is! List) continue;
    final text = StringBuffer();
    for (final part in parts) {
      if (part is! Map || part['thought'] == true) continue;
      final value = part['text'];
      if (value is String) text.write(value);
    }
    if (text.isNotEmpty) return text.toString().trim();
  }
  return null;
}

String? geminiFinishReason(Map<String, dynamic> result) {
  final candidates = result['candidates'];
  if (candidates is! List) return null;
  for (final candidate in candidates) {
    if (candidate is Map && candidate['finishReason'] is String) {
      return (candidate['finishReason'] as String).trim();
    }
  }
  return null;
}

String? geminiPromptBlockReason(Map<String, dynamic> result) {
  final feedback = result['promptFeedback'];
  if (feedback is! Map) return null;
  final reason = feedback['blockReason'];
  return reason is String && reason.trim().isNotEmpty ? reason.trim() : null;
}
