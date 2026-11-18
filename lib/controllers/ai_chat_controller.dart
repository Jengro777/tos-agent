import 'package:flutter/foundation.dart';

import '../models/ai_optimization.dart';

class AiChatController extends ChangeNotifier {
  AiChatController() {
    _messages.add(
      const AiChatMessage(
        role: AiChatRole.assistant,
        text:
            '请通过产品素材中的“开始生成”生成商品信息。'
            '局部 AI 优化尚未接入真实模型。',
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
          text: '对话已清空。请补充产品素材后重新生成，或直接编辑表单。',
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

    _messages.add(
      AiChatMessage(
        role: AiChatRole.assistant,
        text:
            '${attachments.isEmpty ? '' : '已接收 ${attachments.length} 个附件。'}'
            '局部 AI 优化尚未接入真实模型，请补充产品素材后重新生成，或直接编辑表单。',
      ),
    );
    _isSending = false;
    notifyListeners();
  }
}
