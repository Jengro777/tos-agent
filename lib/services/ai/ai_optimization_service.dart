import 'dart:convert';

import '../../models/ai_optimization.dart';
import '../../models/merchant_product.dart';
import '../../models/model_capabilities.dart';
import '../../models/seller_account.dart';
import 'ai_gateway_service.dart';
import 'gemini_response.dart';
import 'structured_image_inputs.dart';
import 'structured_model_request.dart';
import '../media/upload_types.dart';

class AiOptimizationService {
  const AiOptimizationService({required this.gateway});

  final AiGatewayService gateway;

  Future<AiChatReply> optimize({
    required SellerSession session,
    required String model,
    required String provider,
    required AiChatContext context,
    required AiEditTarget target,
    required String userPrompt,
    required String systemPrompt,
    required ProductFormSnapshot product,
    required String sourceMaterial,
    required List<PickedUpload> sourceUploads,
    required List<MerchantCategory> categories,
    required List<MerchantBrand> brands,
    List<AiChatAttachment> attachments = const [],
  }) async {
    final allowedFields = aiAllowedCopyFields(context, target);
    if (allowedFields.isEmpty) {
      return const AiChatReply(
        summary:
            '当前编辑范围暂不支持自动回填，请选择产品名称与标题、分类、关键词、'
            '五点描述、编码或规格名称后再试。',
      );
    }

    final structuredProvider = _resolveProvider(provider, model);
    final providerKey = switch (structuredProvider) {
      StructuredModelProvider.openAi => 'openai',
      StructuredModelProvider.qwen => 'qwen',
      StructuredModelProvider.deepSeek => 'deepseek',
      StructuredModelProvider.zhipu => 'zhipu',
      StructuredModelProvider.gemini => 'gemini',
    };
    final providerLabel = switch (structuredProvider) {
      StructuredModelProvider.openAi => 'OpenAI',
      StructuredModelProvider.qwen => '千问',
      StructuredModelProvider.deepSeek => '深度求索',
      StructuredModelProvider.zhipu => '智谱',
      StructuredModelProvider.gemini => 'Gemini',
    };

    final material = _buildSourceMaterial(sourceMaterial, attachments);
    final imageInputs = <String>[
      ..._uploadImages(sourceUploads),
      ..._attachmentImages(attachments),
    ];
    final capabilities = ModelCapabilities.resolve(
      provider: providerLabel,
      model: model,
    );
    final selectedImages = imageInputs
        .take(capabilities.maxInputImages)
        .toList(growable: false);

    final requestJson = <String, dynamic>{
      'selected_target': target.label,
      'allowed_changes': [
        for (final field in allowedFields)
          {'field': field, 'label': aiProductCopyFieldLabels[field] ?? field},
      ],
      'user_request': userPrompt,
      'source_material': material,
      'current_product': _productJson(product),
      if (categories.isNotEmpty)
        'available_categories': [
          for (final category in categories)
            {'id': category.id, 'path': category.path},
        ],
      if (brands.isNotEmpty)
        'available_brands': [
          for (final brand in brands) {'id': brand.id, 'name': brand.name},
        ],
      'runtime_rules': [
        'Only return changes for allowed_changes.',
        'Never modify a field outside the selected_target.',
        'Use the exact field keys from allowed_changes.',
        'Copy before exactly from current_product.',
        'Use source_material and attached images as the only product facts.',
        'Do not invent product details, prices, stock, certifications, or images.',
        context == AiChatContext.product &&
                target == AiEditTarget.productCategory
            ? 'For category, after must exactly equal one available_categories.path.'
            : 'All customer-facing copy in after must be natural English.',
      ],
    };
    final request = StructuredModelRequestBuilder.build(
      provider: structuredProvider,
      model: model,
      systemPrompt:
          '$systemPrompt\n\n'
          '运行时约束优先级最高：只能修改 allowed_changes 中的字段。'
          'changes[].field 必须使用允许的精确键名，changes[].before 必须与'
          ' current_product 中的当前值一致。不要返回 Markdown。',
      userPrompt: jsonEncode(requestJson),
      purpose: StructuredModelPurpose.optimizationAssistant,
    );
    final payload = Map<String, dynamic>.from(request.payload);
    if (selectedImages.isNotEmpty &&
        capabilities.imageUnderstanding &&
        !request.usesChatCompletions) {
      attachStructuredImageInputs(
        payload: payload,
        provider: providerKey,
        images: selectedImages,
      );
    }
    final gatewayReply = await gateway.chat(
      session: session,
      provider: providerKey,
      model: model,
      payload: payload,
      maxOutputTokens: 4000,
    );
    final content = _responseText(gatewayReply, structuredProvider);
    final Object? decoded;
    try {
      decoded = jsonDecode(content);
    } on FormatException {
      throw const AiGatewayException('AI 优化结果不是有效 JSON，请重试');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const AiGatewayException('AI 优化结果格式不正确');
    }

    final status = decoded['status']?.toString() ?? '';
    final summary = decoded['summary']?.toString().trim() ?? '';
    final warnings = decoded['warnings'] is List
        ? [
            for (final warning in decoded['warnings'] as List)
              if (warning.toString().trim().isNotEmpty)
                warning.toString().trim(),
          ]
        : <String>[];
    if (status == 'rejected') {
      return AiChatReply(
        summary: summary.isEmpty ? '当前请求不适合自动修改，请补充更明确的要求。' : summary,
        warnings: warnings,
      );
    }

    final changes = <AiChatChange>[];
    final rawChanges = decoded['changes'];
    if (rawChanges is List) {
      for (final rawChange in rawChanges.whereType<Map>()) {
        final field = rawChange['field']?.toString().trim() ?? '';
        final after = rawChange['after']?.toString().trim() ?? '';
        if (!allowedFields.contains(field)) {
          warnings.add('已忽略超出当前编辑范围的字段：${field.isEmpty ? '未知字段' : field}');
          continue;
        }
        if (after.isEmpty) {
          warnings.add('已忽略空内容，字段：${aiProductCopyFieldLabels[field] ?? field}');
          continue;
        }
        if (field != 'category' && _containsNonLatinCopy(after)) {
          warnings.add(
            '已忽略非英文内容，字段：${aiProductCopyFieldLabels[field] ?? field}',
          );
          continue;
        }
        final currentValue = _currentFieldValue(product, field);
        if (after == currentValue) continue;
        changes.add(
          AiChatChange(
            field: field,
            before: rawChange['before']?.toString() ?? currentValue,
            after: after,
            reason: rawChange['reason']?.toString().trim() ?? '',
          ),
        );
      }
    }
    return AiChatReply(
      summary: summary.isEmpty
          ? changes.isEmpty
                ? '当前内容无需修改。'
                : '已生成 ${changes.length} 项可应用优化。'
          : summary,
      changes: List.unmodifiable(changes),
      warnings: List.unmodifiable(warnings),
    );
  }
}

StructuredModelProvider _resolveProvider(String provider, String model) {
  final normalized = model.toLowerCase();
  if (provider == '千问' ||
      normalized.startsWith('qwen') ||
      normalized.startsWith('qvq')) {
    return StructuredModelProvider.qwen;
  }
  if (provider == '深度求索' || normalized.startsWith('deepseek')) {
    return StructuredModelProvider.deepSeek;
  }
  if (provider == '智谱' ||
      normalized.startsWith('glm-') ||
      normalized.startsWith('cogview')) {
    return StructuredModelProvider.zhipu;
  }
  if (provider == 'Gemini' ||
      provider == 'Google Gemini' ||
      normalized.startsWith('gemini-')) {
    return StructuredModelProvider.gemini;
  }
  if (provider == 'OpenAI' ||
      normalized.startsWith('gpt-') ||
      normalized.startsWith('chatgpt-') ||
      RegExp(r'^o[1-9](?:-|$)').hasMatch(normalized)) {
    return StructuredModelProvider.openAi;
  }
  throw AiGatewayException('当前模型「$model」没有可用的 AI 优化接口');
}

Map<String, dynamic> _productJson(ProductFormSnapshot product) => {
  'product_name': product.productName,
  'title': product.title,
  'category': product.categoryPath,
  'brand': product.brandName,
  'keywords': product.keywords,
  'bullets': product.bullets,
  'spu_code': product.spuCode,
  'tsin_code': product.tsinCode,
  'fnsku_code': product.fnskuCode,
  'barcode': product.barcode,
  'spec_name': product.specName,
  'secondary_spec_name': product.secondarySpecName,
};

String _currentFieldValue(ProductFormSnapshot product, String field) {
  final json = _productJson(product);
  return json[field]?.toString() ?? '';
}

bool _containsNonLatinCopy(String value) {
  return RegExp(r'[\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af]').hasMatch(value);
}

String _buildSourceMaterial(String text, List<AiChatAttachment> attachments) {
  final buffer = StringBuffer(text.trim());
  for (final attachment in attachments.where((item) => !item.isImage)) {
    if (attachment.size > 1024 * 1024) continue;
    final bytes = attachment.bytes;
    if (bytes == null || bytes.isEmpty) continue;
    try {
      final content = utf8.decode(bytes);
      if (buffer.isNotEmpty) buffer.write('\n\n');
      buffer
        ..write('文件：${attachment.name}\n')
        ..write(content);
    } on FormatException {
      continue;
    }
  }
  final value = buffer.toString();
  return value.length <= 120000 ? value : value.substring(0, 120000);
}

List<String> _uploadImages(List<PickedUpload> uploads) {
  final result = <String>[];
  for (final upload in uploads.where((item) => item.isImage)) {
    final image = _imageInput(
      name: upload.name,
      bytes: upload.bytes,
      previewUrl: upload.previewUrl,
    );
    if (image != null) result.add(image);
  }
  return result;
}

List<String> _attachmentImages(List<AiChatAttachment> attachments) {
  final result = <String>[];
  for (final attachment in attachments.where((item) => item.isImage)) {
    final image = _imageInput(
      name: attachment.name,
      bytes: attachment.bytes,
      previewUrl: attachment.previewUrl,
    );
    if (image != null) result.add(image);
  }
  return result;
}

String? _imageInput({
  required String name,
  required List<int>? bytes,
  required String? previewUrl,
}) {
  if (bytes != null && bytes.isNotEmpty) {
    final extension = name.split('.').last.toLowerCase();
    final mime = switch (extension) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      _ => null,
    };
    if (mime != null) {
      return 'data:$mime;base64,${base64Encode(bytes)}';
    }
  }
  final url = previewUrl?.trim() ?? '';
  final uri = Uri.tryParse(url);
  if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
    return url;
  }
  return null;
}

String _responseText(AiGatewayReply reply, StructuredModelProvider provider) {
  final result = reply.result;
  if (result['error'] != null) {
    throw const AiGatewayException('AI 优化请求失败，请重试');
  }
  if (provider == StructuredModelProvider.deepSeek ||
      provider == StructuredModelProvider.zhipu) {
    final choices = result['choices'];
    if (choices is! List || choices.isEmpty || choices.first is! Map) {
      throw const AiGatewayException('AI 优化服务未返回结果');
    }
    final message = (choices.first as Map)['message'];
    final content = message is Map ? message['content'] : null;
    if (content is String && content.trim().isNotEmpty) return content.trim();
  } else if (provider == StructuredModelProvider.gemini) {
    final text = geminiResponseText(result);
    if (text != null && text.trim().isNotEmpty) return text.trim();
  } else {
    final output = result['output'];
    final buffer = StringBuffer();
    if (output is List) {
      for (final item in output.whereType<Map>()) {
        final content = item['content'];
        if (content is! List) continue;
        for (final part in content.whereType<Map>()) {
          if (part['type'] == 'refusal') {
            throw const AiGatewayException('AI 拒绝处理当前优化请求');
          }
          if (part['type'] == 'output_text' && part['text'] is String) {
            buffer.write(part['text']);
          }
        }
      }
    }
    if (buffer.isNotEmpty) return buffer.toString().trim();
    final outputText = result['output_text'];
    if (outputText is String && outputText.trim().isNotEmpty) {
      return outputText.trim();
    }
  }
  throw const AiGatewayException('AI 优化服务未返回可读取的结果');
}
