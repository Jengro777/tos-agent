/// Attaches verified image inputs to a structured model request.
///
/// OpenAI and Qwen use the Responses API, DeepSeek and Zhipu use Chat
/// Completions, and Gemini uses its own content-part format.
void attachStructuredImageInputs({
  required Map<String, dynamic> payload,
  required String provider,
  required List<String> images,
}) {
  if (images.isEmpty) return;

  if (provider == 'deepseek' || provider == 'zhipu') {
    final rawMessages = payload['messages'];
    if (rawMessages is! List) {
      throw const FormatException('AI 请求缺少 Chat Completions 消息');
    }
    final messages = rawMessages
        .map((message) => Map<String, dynamic>.from(message as Map))
        .toList(growable: false);
    final userIndex = messages.lastIndexWhere(
      (message) => message['role'] == 'user',
    );
    if (userIndex < 0 || messages[userIndex]['content'] is! String) {
      throw const FormatException('AI 请求缺少可附加图片的用户消息');
    }
    messages[userIndex] = {
      'role': 'user',
      'content': [
        {'type': 'text', 'text': messages[userIndex]['content']},
        for (final image in images)
          {
            'type': 'image_url',
            'image_url': {'url': image},
          },
      ],
    };
    payload['messages'] = messages;
    return;
  }

  if (provider == 'gemini') {
    final rawContents = payload['contents'];
    if (rawContents is! List) {
      throw const FormatException('AI 请求缺少 Gemini 内容');
    }
    final contents = rawContents
        .map((content) => Map<String, dynamic>.from(content as Map))
        .toList(growable: false);
    final userIndex = contents.lastIndexWhere(
      (content) => content['role'] == 'user',
    );
    final rawParts = userIndex < 0 ? null : contents[userIndex]['parts'];
    if (rawParts is! List) {
      throw const FormatException('AI 请求缺少 Gemini 用户内容');
    }
    final parts = rawParts
        .map((part) => Map<String, dynamic>.from(part as Map))
        .toList(growable: true);
    for (final image in images) {
      if (image.startsWith('data:')) {
        final comma = image.indexOf(',');
        final header = comma < 0 ? '' : image.substring(5, comma);
        final data = comma < 0 ? '' : image.substring(comma + 1);
        final mimeType = header.split(';').first;
        if (!mimeType.startsWith('image/') || data.isEmpty) {
          throw const FormatException('Gemini 图片素材格式无效');
        }
        parts.add({
          'inline_data': {'mime_type': mimeType, 'data': data},
        });
      } else {
        parts.add({
          'file_data': {'mime_type': _imageMimeType(image), 'file_uri': image},
        });
      }
    }
    contents[userIndex] = {...contents[userIndex], 'parts': parts};
    payload['contents'] = contents;
    return;
  }

  final input = payload['input'];
  if (input is! String) {
    throw const FormatException('AI 请求缺少可附加图片的文字输入');
  }
  payload['input'] = [
    {
      'role': 'user',
      'content': [
        {'type': 'input_text', 'text': input},
        for (final image in images)
          {'type': 'input_image', 'image_url': image, 'detail': 'auto'},
      ],
    },
  ];
}

String _imageMimeType(String url) {
  final path = Uri.tryParse(url)?.path.toLowerCase() ?? '';
  if (path.endsWith('.png')) return 'image/png';
  if (path.endsWith('.webp')) return 'image/webp';
  if (path.endsWith('.heic')) return 'image/heic';
  if (path.endsWith('.heif')) return 'image/heif';
  if (path.endsWith('.gif')) return 'image/gif';
  return 'image/jpeg';
}
