import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/ai_optimization.dart';

class AiChatController extends ChangeNotifier {
  AiChatController() {
    _messages.add(
      const AiChatMessage(
        role: AiChatRole.assistant,
        text:
            '你好，我可以继续优化当前商品。选择“产品信息”或“其它信息”后，'
            '直接告诉我想调整的内容。',
      ),
    );
  }

  final List<AiChatMessage> _messages = [];
  AiChatContext _context = AiChatContext.product;
  bool _isSending = false;

  List<AiChatMessage> get messages => List.unmodifiable(_messages);
  AiChatContext get context => _context;
  bool get isSending => _isSending;

  void setContext(AiChatContext context) {
    if (_context == context) return;
    _context = context;
    notifyListeners();
  }

  void clear() {
    _messages
      ..clear()
      ..add(
        const AiChatMessage(
          role: AiChatRole.assistant,
          text: '对话已清空。接下来想优化标题、属性、物流还是合规信息？',
        ),
      );
    notifyListeners();
  }

  Future<void> send(
    String rawText,
    AiOptimizeCallback onOptimize, {
    AiEditTarget? target,
    String? targetLabel,
    List<AiChatAttachment> attachments = const [],
  }) async {
    final text = rawText.trim();
    if ((text.isEmpty && attachments.isEmpty) || _isSending) return;

    _messages.add(
      AiChatMessage(
        role: AiChatRole.user,
        text: text.isEmpty ? '请分析我上传的附件。' : text,
        targetLabel: targetLabel ?? target?.label,
        attachments: List.unmodifiable(attachments),
      ),
    );
    _isSending = true;
    notifyListeners();

    await Future<void>.delayed(const Duration(milliseconds: 720));
    final kind = _resolveKind(text, _context, target);
    onOptimize(kind, _context);

    _messages.add(
      AiChatMessage(
        role: AiChatRole.assistant,
        text:
            '${attachments.isEmpty ? '' : '已接收 ${attachments.length} 个附件。'}'
            '${_responseFor(kind, target, targetLabel)}',
        changes: _changesFor(kind),
      ),
    );
    _isSending = false;
    notifyListeners();
  }

  AiOptimizationKind _resolveKind(
    String text,
    AiChatContext context,
    AiEditTarget? target,
  ) {
    switch (target) {
      case AiEditTarget.media:
      case AiEditTarget.productVideo:
      case AiEditTarget.productImages:
        return AiOptimizationKind.optimizeProductImages;
      case AiEditTarget.detailImages:
        return AiOptimizationKind.optimizeDetailImages;
      case AiEditTarget.allImages:
        return AiOptimizationKind.optimizeAllImages;
      case AiEditTarget.productCategory:
        return AiOptimizationKind.optimizeProductCategory;
      case AiEditTarget.productName:
        return AiOptimizationKind.optimizeProductName;
      case AiEditTarget.keywords:
        return AiOptimizationKind.optimizeKeywords;
      case AiEditTarget.bullets:
        return AiOptimizationKind.optimizeBullets;
      case AiEditTarget.essentials:
      case AiEditTarget.codes:
      case AiEditTarget.skus:
      case AiEditTarget.attributes:
        return AiOptimizationKind.completeProductAttributes;
      case AiEditTarget.units:
      case AiEditTarget.weightDimensions:
      case AiEditTarget.linkedCodes:
      case AiEditTarget.sourcesAndPricing:
        return AiOptimizationKind.completeProductAttributes;
      case AiEditTarget.services:
      case AiEditTarget.domesticTransport:
      case AiEditTarget.crossBorderTransport:
      case AiEditTarget.afterSale:
        return AiOptimizationKind.optimizeLogistics;
      case AiEditTarget.compliance:
        return AiOptimizationKind.optimizeCompliance;
      case AiEditTarget.productInfo:
      case AiEditTarget.otherInfo:
      case null:
        break;
    }
    final normalized = text.toLowerCase();
    if (normalized.contains('完整') ||
        normalized.contains('全面') ||
        normalized.contains('全部') ||
        normalized.contains('检查') ||
        normalized.contains('必填')) {
      return AiOptimizationKind.fullAudit;
    }
    if (normalized.contains('属性') ||
        normalized.contains('规格') ||
        normalized.contains('材质') ||
        normalized.contains('参数')) {
      return AiOptimizationKind.completeProductAttributes;
    }
    if (normalized.contains('合规') ||
        normalized.contains('证书') ||
        normalized.contains('认证') ||
        normalized.contains('危险品')) {
      return AiOptimizationKind.optimizeCompliance;
    }
    if (normalized.contains('物流') ||
        normalized.contains('运输') ||
        normalized.contains('跨境') ||
        normalized.contains('发货') ||
        normalized.contains('售后')) {
      return AiOptimizationKind.optimizeLogistics;
    }
    if (normalized.contains('标题') ||
        normalized.contains('文案') ||
        normalized.contains('卖点') ||
        normalized.contains('关键词') ||
        normalized.contains('描述')) {
      return AiOptimizationKind.improveProductCopy;
    }
    return context == AiChatContext.product
        ? AiOptimizationKind.improveProductCopy
        : AiOptimizationKind.optimizeLogistics;
  }

  String _responseFor(
    AiOptimizationKind kind,
    AiEditTarget? target,
    String? targetLabel,
  ) {
    final response = switch (kind) {
      AiOptimizationKind.improveProductCopy =>
        '已优化产品标题、搜索关键词和五点描述，并保留你已填写的有效信息。',
      AiOptimizationKind.optimizeProductCategory => '已仅优化商品分类，未修改产品标题或其他产品信息。',
      AiOptimizationKind.optimizeProductName => '已仅优化产品名称和标题，未修改关键词、五点描述或其他字段。',
      AiOptimizationKind.optimizeKeywords => '已仅优化搜索关键字，未修改标题、分类或五点描述。',
      AiOptimizationKind.optimizeBullets => '已仅优化五点描述，未修改标题、分类或搜索关键字。',
      AiOptimizationKind.completeProductAttributes =>
        '已补齐产品属性，并检查规格模式与 SKU 组合。',
      AiOptimizationKind.optimizeProductImages =>
        '已分析商品主图、轮播图和视频，并整理可重新生成的图片优化建议。',
      AiOptimizationKind.optimizeDetailImages =>
        '已分析详情图内容与展示顺序，并整理可重新优化的详情图建议。',
      AiOptimizationKind.optimizeAllImages =>
        '已检查商品主图、轮播图、详情图和视频，并整理完整的图片优化建议。',
      AiOptimizationKind.optimizeLogistics => '已整理发货时效、国内运费、跨境三段运输和售后承诺。',
      AiOptimizationKind.optimizeCompliance => '已补充合规类别、危险品信息和出口认证建议，请按实际资质确认。',
      AiOptimizationKind.fullAudit => '已完成产品信息与其它信息的整体检查，并应用了可安全补充的优化项。',
    };
    if (target == null ||
        target == AiEditTarget.productInfo ||
        target == AiEditTarget.otherInfo) {
      return response;
    }
    return '已针对“${targetLabel ?? target.label}”完成重新优化。$response';
  }

  List<String> _changesFor(AiOptimizationKind kind) {
    return switch (kind) {
      AiOptimizationKind.improveProductCopy => const [
        '标题更聚焦搜索意图',
        '关键词覆盖核心卖点',
        '五点描述结构更清晰',
      ],
      AiOptimizationKind.optimizeProductCategory => const ['校准商品分类匹配'],
      AiOptimizationKind.optimizeProductName => const ['优化产品名称与标题'],
      AiOptimizationKind.optimizeKeywords => const ['优化搜索关键字覆盖'],
      AiOptimizationKind.optimizeBullets => const ['优化五点描述结构'],
      AiOptimizationKind.completeProductAttributes => const [
        '补齐关键产品属性',
        '检查规格与 SKU',
      ],
      AiOptimizationKind.optimizeProductImages => const [
        '重新分析主图与轮播图',
        '检查视频展示内容',
      ],
      AiOptimizationKind.optimizeDetailImages => const ['重新分析详情图', '优化详情图展示顺序'],
      AiOptimizationKind.optimizeAllImages => const [
        '检查全部商品图片',
        '统一图片优化方向',
        '补全详情图结构',
      ],
      AiOptimizationKind.optimizeLogistics => const [
        '补充发货时效',
        '优化跨境运输结构',
        '完善售后承诺',
      ],
      AiOptimizationKind.optimizeCompliance => const ['补充合规类别', '检查危险品与出口认证'],
      AiOptimizationKind.fullAudit => const [
        '产品文案已检查',
        '属性与 SKU 已检查',
        '物流与合规已检查',
      ],
    };
  }
}
