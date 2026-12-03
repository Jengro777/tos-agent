import 'dart:typed_data';

enum AiChatContext { product, other }

enum AiOptimizationKind {
  improveProductCopy,
  optimizeProductCategory,
  optimizeProductName,
  optimizeKeywords,
  optimizeBullets,
  completeProductAttributes,
  optimizeProductImages,
  optimizeDetailImages,
  optimizeAllImages,
  optimizeLogistics,
  optimizeCompliance,
  fullAudit,
}

enum AiEditTarget {
  productInfo(label: '整个产品信息', suggestions: ['全面检查产品信息', '补齐必填字段']),
  productCategory(label: '商品分类', suggestions: ['优化商品分类', '检查类目匹配']),
  productName(label: '产品名称与标题', suggestions: ['优化产品名称和标题', '重新优化这个标题']),
  essentials(label: '基础信息', suggestions: ['检查基础信息', '补齐缺失的基础字段']),
  codes(label: '编码信息', suggestions: ['检查编码信息', '补齐商品编码']),
  skus(label: 'SKU 与规格', suggestions: ['优化 SKU 规格', '补齐产品属性']),
  attributes(label: '产品属性', suggestions: ['补齐产品属性', '优化属性名称']),
  keywords(label: '搜索关键字', suggestions: ['优化搜索关键字', '重新生成关键词']),
  bullets(label: '五点描述', suggestions: ['优化五点描述', '重写商品卖点']),
  media(label: '媒体资源', suggestions: ['重新优化商品图片', '检查主图与视频']),
  productVideo(label: '商品视频', suggestions: ['重新分析商品视频', '检查视频封面与内容']),
  productImages(label: '商品图片', suggestions: ['重新优化商品图片', '检查主图与轮播图']),
  detailImages(label: '详情图', suggestions: ['重新优化详情图', '检查详情图顺序']),
  allImages(label: '所有图片', suggestions: ['重新优化所有图片', '检查全部图片']),
  otherInfo(label: '整个其它信息', suggestions: ['全面检查其它信息', '优化物流与合规信息']),
  units(label: '单位设置', suggestions: ['检查单位换算', '补齐单位设置']),
  weightDimensions(label: '重量与尺寸', suggestions: ['检查重量与尺寸', '优化物流计费信息']),
  services(label: '服务与承诺', suggestions: ['优化服务承诺', '检查发货时效']),
  domesticTransport(label: '国内运输', suggestions: ['优化国内运输方案', '检查运费模板']),
  crossBorderTransport(label: '跨境运输', suggestions: ['优化跨境物流方案', '检查三段运输']),
  afterSale(label: '售后承诺', suggestions: ['优化售后承诺', '检查退换货政策']),
  compliance(label: '特殊商品合规', suggestions: ['检查合规信息', '补齐资质认证']),
  linkedCodes(label: '关联编码', suggestions: ['检查关联编码', '补齐外部系统编码']),
  sourcesAndPricing(label: '来源与阶梯价', suggestions: ['检查来源信息', '优化阶梯价格']);

  const AiEditTarget({required this.label, required this.suggestions});

  final String label;
  final List<String> suggestions;
}

enum AiChatRole { assistant, user }

class AiChatMessage {
  const AiChatMessage({
    required this.role,
    required this.text,
    this.changes = const [],
    this.targetLabel,
    this.attachments = const [],
  });

  final AiChatRole role;
  final String text;
  final List<String> changes;
  final String? targetLabel;
  final List<AiChatAttachment> attachments;
}

class AiChatAttachment {
  const AiChatAttachment({
    required this.name,
    required this.size,
    required this.kind,
    this.previewUrl,
    this.bytes,
  });

  final String name;
  final int size;
  final AiChatAttachmentKind kind;
  final String? previewUrl;
  final Uint8List? bytes;

  bool get isImage => kind == AiChatAttachmentKind.image;
}

enum AiChatAttachmentKind { image, file }

class AiChatRequest {
  const AiChatRequest({
    required this.prompt,
    required this.context,
    required this.target,
    required this.targetLabel,
    this.attachments = const [],
  });

  final String prompt;
  final AiChatContext context;
  final AiEditTarget target;
  final String targetLabel;
  final List<AiChatAttachment> attachments;
}

typedef AiChatRequestHandler = Future<AiChatReply> Function(
  AiChatRequest request,
);

typedef AiOptimizeCallback = void Function(
  AiOptimizationKind kind,
  AiChatContext context,
);

typedef AiTargetSelected = void Function(
  AiEditTarget target,
  Set<String> assetLabels,
);

const aiProductCopyFieldLabels = <String, String>{
  'product_name': '产品名称',
  'title': '销售标题',
  'category': '商品分类',
  'brand': '品牌',
  'keywords': '搜索关键字',
  'bullets': '五点描述',
  'spu_code': 'SPU 编码',
  'tsin_code': 'TSIN 编码',
  'fnsku_code': 'FNSKU 编码',
  'barcode': '条码',
  'spec_name': '规格名称',
  'secondary_spec_name': '第二规格名称',
};

List<String> aiAllowedCopyFields(AiChatContext context, AiEditTarget target) {
  if (context != AiChatContext.product) return const [];
  return switch (target) {
    AiEditTarget.productCategory => const ['category'],
    AiEditTarget.productName => const ['product_name', 'title'],
    AiEditTarget.codes => const [
      'spu_code',
      'tsin_code',
      'fnsku_code',
      'barcode',
    ],
    AiEditTarget.skus => const ['spec_name', 'secondary_spec_name'],
    AiEditTarget.keywords => const ['keywords'],
    AiEditTarget.bullets => const ['bullets'],
    _ => const [],
  };
}

class AiChatChange {
  const AiChatChange({
    required this.field,
    required this.before,
    required this.after,
    required this.reason,
  });

  final String field;
  final String before;
  final String after;
  final String reason;

  String get displayLabel => aiProductCopyFieldLabels[field] ?? field;
}

class AiChatReply {
  const AiChatReply({
    required this.summary,
    this.changes = const [],
    this.warnings = const [],
    this.applied = false,
  });

  final String summary;
  final List<AiChatChange> changes;
  final List<String> warnings;
  final bool applied;
}
