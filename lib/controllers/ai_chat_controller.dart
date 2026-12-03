import 'package:flutter/foundation.dart';

import '../models/ai_optimization.dart';

class AiChatController extends ChangeNotifier {
  AiChatController() {
    _messages.add(
      const AiChatMessage(
        role: AiChatRole.assistant,
        text:
            '请选择一个具体的编辑范围，然后告诉我希望如何优化。'
            '我会依据当前商品信息和产品素材修改该范围，并回填到表单。',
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
          text: '对话已清空。请选择编辑范围并说明需要优化的内容。',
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
    AiChatRequestHandler? requestHandler,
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

    try {
      if (requestHandler == null || target == null) {
        throw StateError('AI 优化服务尚未配置');
      }
      final reply = await requestHandler(
        AiChatRequest(
          prompt: text,
          context: _context,
          target: target,
          targetLabel: targetLabel ?? target.label,
          attachments: List.unmodifiable(attachments),
        ),
      );
      if (reply.applied) {
        onOptimize(_optimizationKindFor(target), _context);
      }
      _messages.add(
        AiChatMessage(
          role: AiChatRole.assistant,
          text: reply.warnings.isEmpty
              ? reply.summary
              : '${reply.summary}\n\n注意：${reply.warnings.join('；')}',
          changes: [
            for (final change in reply.changes)
              '${change.displayLabel}：${change.after}',
          ],
        ),
      );
    } on Object catch (error) {
      _messages.add(
        AiChatMessage(role: AiChatRole.assistant, text: 'AI 优化失败：$error'),
      );
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }
}

AiOptimizationKind _optimizationKindFor(AiEditTarget target) {
  return switch (target) {
    AiEditTarget.productCategory => AiOptimizationKind.optimizeProductCategory,
    AiEditTarget.productName => AiOptimizationKind.optimizeProductName,
    AiEditTarget.keywords => AiOptimizationKind.optimizeKeywords,
    AiEditTarget.bullets => AiOptimizationKind.optimizeBullets,
    AiEditTarget.skus ||
    AiEditTarget.attributes => AiOptimizationKind.completeProductAttributes,
    _ => AiOptimizationKind.improveProductCopy,
  };
}
