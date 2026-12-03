const publishProductResponseJsonSchema = <String, dynamic>{
  'type': 'object',
  'description': 'A response object containing one single-SKU or multi-SKU ecommerce listing with English copy and verified source images.',
  'additionalProperties': false,
  'required': ['listing'],
  'properties': {
    'listing': {
      'description': 'The generated ecommerce listing. Use exactly one branch of the union.',
      'anyOf': [
        {
          'type': 'object',
          'additionalProperties': false,
          'required': [
            'product_type',
            'product_name',
            'sku',
            'brand',
            'category',
            'category_id',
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
            'product_name': _englishCopySchema,
            'sku': {'type': 'string'},
            'brand': {
              'type': 'string',
              'description': 'English brand name or accurate Latin transliteration; empty when unknown.',
            },
            'brand_id': {
              'type': 'string',
              'description': 'Original platform brand ID; internal reference, not display copy.',
            },
            'category': {
              'type': 'string',
              'description': 'English display category, never a non-English platform path.',
            },
            'category_id': {
              'type': 'string',
              'description': 'Platform category ID selected from category_catalog by matching the actual product. Empty only when no catalog category matches; never use the first item by default.',
            },
            'specifications': _englishObjectSchema,
            'attributes': _englishObjectSchema,
            'price': _englishObjectSchema,
            'description': _publishDescriptionSchema,
            'carousel_images': _publishImageArraySchema,
            'detail_images': _publishDetailImageArraySchema,
            'meta_info': _englishObjectSchema,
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
            'category_id',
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
            'product_name': _englishCopySchema,
            'parent_sku': {'type': 'string'},
            'brand': {
              'type': 'string',
              'description': 'English brand name or accurate Latin transliteration; empty when unknown.',
            },
            'brand_id': {
              'type': 'string',
              'description': 'Original platform brand ID; internal reference, not display copy.',
            },
            'category': {
              'type': 'string',
              'description': 'English display category, never a non-English platform path.',
            },
            'category_id': {
              'type': 'string',
              'description': 'Platform category ID selected from category_catalog by matching the actual product. Empty only when no catalog category matches; never use the first item by default.',
            },
            'variant_type': {
              'type': 'string',
              'enum': [
                'design_only',
                'color_only',
                'size_only',
                'design_and_size',
                'color_and_size',
                'design_color_and_size',
              ],
            },
            'variant_dimensions': _englishObjectSchema,
            'base_specifications': _englishObjectSchema,
            'attributes': _englishObjectSchema,
            'price_range': _englishObjectSchema,
            'variants': {
              'type': 'array',
              'minItems': 1,
              'items': _publishVariantSchema,
            },
            'description': _publishDescriptionSchema,
            'carousel_images': _publishImageArraySchema,
            'detail_images': _publishDetailImageArraySchema,
            'meta_info': _englishObjectSchema,
          },
        },
      ],
    },
  },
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

const _englishCopySchema = <String, dynamic>{
  'type': 'string',
  'description': 'English-language copy only; no non-Latin-script text.',
};

const _englishObjectSchema = <String, dynamic>{
  'type': 'object',
  'description': 'All generated field names and textual values must be in English; retain factual identifiers only as identifiers.',
};

const _publishVariantSchema = <String, dynamic>{
  'type': 'object',
  'additionalProperties': false,
  'required': [
    'child_sku',
    'variant',
    'color',
    'size',
    'sale_CNY',
    'stock',
    'image_url',
  ],
  'properties': {
    'child_sku': {
      'type': 'string',
      'description': 'The exact source SKU code, style code, or model code.',
    },
    'variant': {
      'type': 'string',
      'description': 'The visible design, style, pattern, color, or size value that distinguishes this SKU, in English. Empty only when another variant field carries the value.',
    },
    'color': _englishCopySchema,
    'size': _englishCopySchema,
    'sale_CNY': {
      'type': ['number', 'null'],
      'description': 'Verified CNY sale price, or null when unknown.',
    },
    'stock': {
      'type': ['number', 'null'],
      'description': 'Verified stock for this SKU, or null when unknown.',
    },
    'image_url': {
      'type': 'string',
      'description': 'A verified source image URL for this SKU, or an empty string when none is known.',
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
    'seo_title': _englishCopySchema,
    'short_description': _englishCopySchema,
    'key_features': {
      'type': 'array',
      'items': _englishCopySchema,
      'minItems': 5,
      'maxItems': 5,
    },
    'full_description': _englishCopySchema,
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
      'url': {
        'type': 'string',
        'description': 'An existing source image URL retained only after actual visual verification finds no visible text or English text only, including logos, labels and watermarks.',
      },
      'alt_text': _englishCopySchema,
      'focus_keyword': _englishCopySchema,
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
      'url': {
        'type': 'string',
        'description': 'An existing source image URL retained only after actual visual verification finds no visible text or English text only, including logos, labels and watermarks.',
      },
      'title': _englishCopySchema,
      'description': _englishCopySchema,
    },
  },
};
