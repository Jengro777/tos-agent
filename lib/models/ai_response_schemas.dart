const publishProductResponseJsonSchema = <String, dynamic>{
  'type': 'object',
  'description': 'A single-SKU or multi-SKU ecommerce product listing.',
  'oneOf': [
    {
      'type': 'object',
      'additionalProperties': false,
      'required': [
        'product_type',
        'product_name',
        'sku',
        'brand',
        'category',
        'specifications',
        'attributes',
        'price',
        'description',
        'carousel_images',
        'detail_images',
        'meta_info',
      ],
      'properties': {
        'product_type': {
          'type': 'string',
          'enum': ['single'],
        },
        'product_name': {'type': 'string'},
        'sku': {'type': 'string'},
        'brand': {'type': 'string'},
        'category': {'type': 'string'},
        'specifications': {'type': 'object'},
        'attributes': {'type': 'object'},
        'price': {'type': 'object'},
        'description': _publishDescriptionSchema,
        'carousel_images': _publishImageArraySchema,
        'detail_images': _publishDetailImageArraySchema,
        'meta_info': {'type': 'object'},
      },
    },
    {
      'type': 'object',
      'additionalProperties': false,
      'required': [
        'product_type',
        'product_name',
        'parent_sku',
        'brand',
        'category',
        'variant_type',
        'variant_dimensions',
        'base_specifications',
        'attributes',
        'price_range',
        'variants',
        'description',
        'carousel_images',
        'detail_images',
        'meta_info',
      ],
      'properties': {
        'product_type': {
          'type': 'string',
          'enum': ['multi'],
        },
        'product_name': {'type': 'string'},
        'parent_sku': {'type': 'string'},
        'brand': {'type': 'string'},
        'category': {'type': 'string'},
        'variant_type': {
          'type': 'string',
          'enum': ['color_only', 'size_only', 'color_and_size'],
        },
        'variant_dimensions': {'type': 'object'},
        'base_specifications': {'type': 'object'},
        'attributes': {'type': 'object'},
        'price_range': {'type': 'object'},
        'variants': {
          'type': 'array',
          'items': {'type': 'object'},
        },
        'description': _publishDescriptionSchema,
        'carousel_images': _publishImageArraySchema,
        'detail_images': _publishDetailImageArraySchema,
        'meta_info': {'type': 'object'},
      },
    },
  ],
};

const assistantResponseJsonSchema = <String, dynamic>{
  'type': 'object',
  'additionalProperties': false,
  'required': ['status', 'target', 'summary', 'changes', 'warnings'],
  'properties': {
    'status': {
      'type': 'string',
      'enum': ['success', 'needs_confirmation', 'rejected'],
    },
    'target': {'type': 'string'},
    'summary': {'type': 'string'},
    'changes': {
      'type': 'array',
      'items': {
        'type': 'object',
        'additionalProperties': false,
        'required': ['field', 'before', 'after', 'reason'],
        'properties': {
          'field': {'type': 'string'},
          'before': {'type': 'string'},
          'after': {'type': 'string'},
          'reason': {'type': 'string'},
        },
      },
    },
    'warnings': {
      'type': 'array',
      'items': {'type': 'string'},
    },
  },
};

const _publishDescriptionSchema = <String, dynamic>{
  'type': 'object',
  'additionalProperties': false,
  'required': [
    'seo_title',
    'short_description',
    'key_features',
    'full_description',
  ],
  'properties': {
    'seo_title': {'type': 'string'},
    'short_description': {'type': 'string'},
    'key_features': {
      'type': 'array',
      'items': {'type': 'string'},
      'minItems': 5,
      'maxItems': 5,
    },
    'full_description': {'type': 'string'},
  },
};

const _publishImageArraySchema = <String, dynamic>{
  'type': 'array',
  'maxItems': 5,
  'items': {
    'type': 'object',
    'additionalProperties': false,
    'required': ['order', 'url', 'alt_text', 'focus_keyword'],
    'properties': {
      'order': {'type': 'integer'},
      'url': {'type': 'string'},
      'alt_text': {'type': 'string'},
      'focus_keyword': {'type': 'string'},
    },
  },
};

const _publishDetailImageArraySchema = <String, dynamic>{
  'type': 'array',
  'maxItems': 7,
  'items': {
    'type': 'object',
    'additionalProperties': false,
    'required': ['order', 'type', 'url', 'title', 'description'],
    'properties': {
      'order': {'type': 'integer'},
      'type': {'type': 'string'},
      'url': {'type': 'string'},
      'title': {'type': 'string'},
      'description': {'type': 'string'},
    },
  },
};
