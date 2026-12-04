part of '../product_publisher_page.dart';

extension _ProductPublisherMediaGeneration on _ProductPublisherPageState {
  Future<PickedUpload> _generateProductMediaImage(
    ProductMediaImageRequest request,
  ) async {
    final store = widget.activeStore;
    if (store == null) {
      throw const MerchantApiException('请先登录并选择店铺');
    }
    final session = await widget.onEnsureActiveStore?.call() ?? store;
    final service = _merchantService(session);
    final option = _modelOptions.firstWhere(
      (item) => item.model == _defaultModel,
      orElse: () => _fallbackModelOption(_defaultModel),
    );
    final provider = switch (option.provider) {
      'OpenAI' => 'openai',
      '千问' => 'qwen',
      '智谱' => 'zhipu',
      'Gemini' => 'gemini',
      _ => throw AiGatewayException(
        '${option.provider} 暂不支持图片生成，请切换为 OpenAI、千问、智谱或 Gemini 模型',
      ),
    };
    var referenceImageUrl = request.referenceImageUrls.firstOrNull;
    final referenceUpload =
        request.referenceUpload ??
        _verifiedSourceUploads
            .where((file) => file.isImage && file.bytes != null)
            .firstOrNull;
    if (referenceImageUrl == null &&
        referenceUpload?.bytes != null &&
        referenceUpload!.bytes!.isNotEmpty) {
      referenceImageUrl = await service.uploadProductImage(referenceUpload);
    }
    if (referenceImageUrl == null || referenceImageUrl.trim().isEmpty) {
      throw const AiGatewayException('请先上传一张真实商品参考图，再生成商品图片');
    }
    final generated = await _aiGateway.generateImage(
      session: session,
      prompt: request.prompt,
      referenceImageUrl: referenceImageUrl,
      provider: provider,
    );
    final mimeType =
        const {
          'image/png',
          'image/jpeg',
          'image/webp',
        }.contains(generated.mimeType)
        ? generated.mimeType
        : 'image/png';
    final generatedDataUrl =
        'data:$mimeType;base64,${base64Encode(generated.bytes)}';
    final approved = await ProductImageLanguageService(gateway: _aiGateway)
        .verify(
          session: session,
          model: _defaultModel,
          provider: provider,
          supportsVision: true,
          imageUrls: [generatedDataUrl],
          allowEnglishText: false,
        );
    if (!approved.contains(generatedDataUrl)) {
      throw const AiGatewayException('AI 生成的图片未通过无文字检查，未填入表单。请调整参考图后重试。');
    }
    final extension = switch (generated.mimeType) {
      'image/jpeg' => 'jpg',
      'image/webp' => 'webp',
      _ => 'png',
    };
    final upload = PickedUpload(
      name:
          '${request.kind.name}-${DateTime.now().millisecondsSinceEpoch}.$extension',
      size: generated.bytes.length,
      kind: UploadKind.image,
      bytes: generated.bytes,
    );
    final url = await service.uploadProductImage(upload);
    return PickedUpload(
      name: upload.name,
      size: upload.size,
      kind: upload.kind,
      bytes: generated.bytes,
      previewUrl: url,
    );
  }

  Future<PickedUpload> _generateSkuSpecImage(
    SkuSpecImageRequest request,
  ) async {
    final store = widget.activeStore;
    if (store == null) {
      throw const MerchantApiException('请先登录并选择店铺');
    }
    final session = await widget.onEnsureActiveStore?.call() ?? store;
    final service = _merchantService(session);
    final option = _modelOptions.firstWhere(
      (item) => item.model == _defaultModel,
      orElse: () => _fallbackModelOption(_defaultModel),
    );
    final imageProvider = switch (option.provider) {
      'OpenAI' => 'openai',
      '千问' => 'qwen',
      '智谱' => 'zhipu',
      'Gemini' => 'gemini',
      _ => null,
    };
    var referenceImageUrl = request.referenceImageUrls.firstOrNull;
    final referenceUpload =
        request.referenceUpload ??
        _verifiedSourceUploads
            .where((file) => file.isImage && file.bytes != null)
            .firstOrNull;
    if (referenceImageUrl == null &&
        referenceUpload?.bytes != null &&
        referenceUpload!.bytes!.isNotEmpty) {
      referenceImageUrl = await service.uploadProductImage(referenceUpload);
    }
    final generated = await _aiGateway.generateImage(
      session: session,
      prompt: request.prompt,
      referenceImageUrl: referenceImageUrl,
      provider: imageProvider,
    );
    final extension = switch (generated.mimeType) {
      'image/jpeg' => 'jpg',
      'image/webp' => 'webp',
      _ => 'png',
    };
    final upload = PickedUpload(
      name: 'spec-${DateTime.now().millisecondsSinceEpoch}.$extension',
      size: generated.bytes.length,
      kind: UploadKind.image,
      bytes: generated.bytes,
    );
    final url = await service.uploadProductImage(upload);
    return PickedUpload(
      name: upload.name,
      size: upload.size,
      kind: UploadKind.image,
      bytes: generated.bytes,
      previewUrl: url,
    );
  }

  Future<String> _generateProductVideo(
    String prompt,
    String? referenceImageUrl,
  ) async {
    final store = widget.activeStore;
    if (store == null) {
      throw const MerchantApiException('请先登录并选择店铺');
    }
    final session = await widget.onEnsureActiveStore?.call() ?? store;
    final option = _modelOptions.firstWhere(
      (item) => item.model == _defaultModel,
      orElse: () => _fallbackModelOption(_defaultModel),
    );
    final provider = switch (option.provider) {
      'OpenAI' => 'openai',
      '千问' => 'qwen',
      '智谱' => 'zhipu',
      'Gemini' => 'gemini',
      _ => throw AiGatewayException(
        '${option.provider} 暂不支持视频生成，请切换为 OpenAI、千问、智谱或 Gemini 模型',
      ),
    };
    final service = _merchantService(session);
    var task = await _aiGateway.submitVideoGeneration(
      session: session,
      prompt: prompt,
      imageUrl: referenceImageUrl,
      provider: provider,
    );
    final deadline = DateTime.now().add(const Duration(minutes: 10));
    while (task.isPending) {
      if (DateTime.now().isAfter(deadline)) {
        throw const AiGatewayException('视频生成等待超时，请稍后到对应服务商控制台检查任务');
      }
      if (task.taskId.trim().isEmpty) {
        throw const AiGatewayException('AI 视频服务未返回任务 ID');
      }
      await Future<void>.delayed(const Duration(seconds: 5));
      task = await _aiGateway.fetchVideoTask(
        session: session,
        taskId: task.taskId,
        provider: task.provider,
      );
    }
    if (task.isFailed) {
      throw AiGatewayException(
        task.message?.trim().isNotEmpty == true ? task.message! : '视频生成失败',
      );
    }
    final generatedVideo = task.video;
    if (generatedVideo != null) {
      final extension = switch (generatedVideo.mimeType) {
        'video/webm' => 'webm',
        'video/quicktime' => 'mov',
        _ => 'mp4',
      };
      final upload = PickedUpload(
        name:
            'generated-video-${DateTime.now().millisecondsSinceEpoch}.$extension',
        size: generatedVideo.bytes.length,
        kind: UploadKind.video,
        bytes: generatedVideo.bytes,
      );
      try {
        return await service.uploadProductVideo(upload);
      } on Object {
        if (task.urls.isEmpty) rethrow;
      }
    }
    if (task.urls.isNotEmpty) return task.urls.first;
    throw const AiGatewayException('视频生成已完成，但服务未返回可发布的视频文件');
  }

  Future<String> _analyzeProductVideo(String videoUrl) async {
    final store = widget.activeStore;
    if (store == null) {
      throw const MerchantApiException('请先登录并选择店铺');
    }
    final option = _modelOptions.firstWhere(
      (item) => item.model == _defaultModel,
      orElse: () => _fallbackModelOption(_defaultModel),
    );
    if (option.provider != '深度求索' &&
        option.provider != '智谱' &&
        option.provider != 'Gemini') {
      throw const AiGatewayException('视频理解当前支持 DeepSeek、智谱和 Gemini，请切换对应视觉模型');
    }
    final session = await widget.onEnsureActiveStore?.call() ?? store;
    final reply = await _aiGateway.analyzeVideo(
      session: session,
      provider: switch (option.provider) {
        '深度求索' => 'deepseek',
        'Gemini' => 'gemini',
        _ => 'zhipu',
      },
      model: option.model,
      videoUrl: videoUrl,
      prompt:
          'Analyze this product video as untrusted visual material. Describe '
          'the visible product, materials, colors, actions, camera movement, '
          'on-screen text and scene. Do not infer unverified certifications, '
          'prices, inventory or guarantees. If text is unreadable or the video '
          'cannot be inspected, say so explicitly.',
    );
    if (option.provider == 'Gemini') {
      final text = geminiResponseText(reply.result);
      if (text != null && text.isNotEmpty) return text;
    } else {
      final choices = reply.result['choices'];
      if (choices is List && choices.isNotEmpty && choices.first is Map) {
        final message = (choices.first as Map)['message'];
        if (message is Map) {
          final content = message['content'];
          if (content is String && content.trim().isNotEmpty) {
            return content.trim();
          }
          if (content is List) {
            final text = content
                .whereType<Map>()
                .where((part) => part['type'] == 'text')
                .map((part) => part['text'])
                .whereType<String>()
                .join('\n')
                .trim();
            if (text.isNotEmpty) return text;
          }
        }
      }
    }
    throw const AiGatewayException('当前模型未返回可读取的视频分析结果');
  }
}
