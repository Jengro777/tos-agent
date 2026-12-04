import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/merchant_product.dart';
import '../../models/seller_account.dart';
import '../media/upload_types.dart';

class MerchantApiException implements Exception {
  const MerchantApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

class MerchantApiService {
  MerchantApiService({
    required this.session,
    http.Client? client,
    this.language = 'en',
  }) : _client = client ?? http.Client();

  final SellerSession session;
  final http.Client _client;
  final String language;

  String get _base =>
      session.environment.loginApiBase.replaceFirst(RegExp(r'/+$'), '');

  Map<String, String> get _headers => {
    'Authorization': session.token.authorization,
    'Content-Type': 'application/json',
    'ClientType': 'web',
    'Language': language,
    'Site': session.site,
    'Version': '',
  };

  Future<List<MerchantProductSummary>> loadDrafts({
    int page = 1,
    int pageSize = 20,
    String titleKeyword = '',
  }) {
    return _loadProductPage(
      '/product/goods/seller/draft/query',
      page: page,
      pageSize: pageSize,
      titleKeyword: titleKeyword,
    );
  }

  Future<List<MerchantProductSummary>> loadPendingReview({
    int page = 1,
    int pageSize = 20,
    String titleKeyword = '',
  }) {
    return _loadProductPage(
      '/product/goods/seller/check/query',
      page: page,
      pageSize: pageSize,
      titleKeyword: titleKeyword,
      pendingReview: true,
    );
  }

  Future<Map<String, dynamic>> loadExamineDetail(String id) async {
    final payload = await _getJson('/product/goods/seller/get/examine/$id');
    final data = _unwrap(payload);
    return data is Map ? data.cast<String, dynamic>() : payload;
  }

  Future<MerchantProductDetail> loadDraftDetail(String id) async {
    return MerchantProductDetail.fromJson(await loadExamineDetail(id));
  }

  Future<List<MerchantCategory>> loadCategories() async {
    final payload = await _postJson('/product/category/list/tree', {
      'keyword': '',
      'status': 1,
    });
    final data = _unwrap(payload);
    final categories = <MerchantCategory>[];
    if (data is List) {
      for (final item in data) {
        _flattenCategory(item, '', categories);
      }
    }
    categories.sort((a, b) => a.path.compareTo(b.path));
    return categories;
  }

  Future<List<MerchantBrand>> loadBrands() async {
    final payload = await _getJson('/product/brand/seller/list/can/use');
    final data = _unwrap(payload);
    if (data is! List) return const [];
    final brands = <MerchantBrand>[];
    for (final item in data) {
      if (item is! Map) continue;
      final values = item.cast<String, dynamic>();
      final id = _text(values['id']);
      final name = _firstText([values['brandName'], values['name'], id]);
      if (id.isNotEmpty && name.isNotEmpty) {
        brands.add(MerchantBrand(id: id, name: name));
      }
    }
    brands.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return brands;
  }

  Future<List<Map<String, dynamic>>> loadCategoryServices(
    String categoryId, {
    int deliveryType = 1,
  }) async {
    final payload = await _getJson(
      '/product/category/seller/get/serviceConfig/$categoryId'
      '?deliveryType=$deliveryType',
    );
    final data = _unwrap(payload);
    if (data is! Map) return const [];
    final configs = data['configs'];
    if (configs is! List) return const [];
    return configs.whereType<Map>().map((item) {
      return item.cast<String, dynamic>();
    }).toList();
  }

  Future<List<Map<String, dynamic>>> loadCategoryAttributes(
    String categoryId,
  ) async {
    final payload = await _getJson(
      '/product/mmsGoodsAttribute/seller/listGoodsAttributeByCategoryId'
      '?categoryId=$categoryId',
    );
    final data = _unwrap(payload);
    if (data is! List) return const [];
    return data.whereType<Map>().map((item) {
      return item.cast<String, dynamic>();
    }).toList();
  }

  Future<MerchantCategorySpecification?> loadCategorySpecification(
    String categoryId,
  ) async {
    final encodedId = Uri.encodeComponent(categoryId);
    final payload = await _getJson(
      '/product/mmsGoodsSpecModel/seller/listGoodsSpecModelByCategoryId'
      '?categoryId=$encodedId',
    );
    final data = _unwrap(payload);
    final candidates = data is List
        ? data
        : data is Map && data['records'] is List
        ? data['records'] as List
        : const <Object>[];
    final specifications = [
      for (final item in candidates.whereType<Map>())
        if (_firstText([item['cnSpecName'], item['specName'], item['name']])
            .isNotEmpty)
          item.cast<String, dynamic>(),
    ];
    if (specifications.isEmpty) return null;
    return MerchantCategorySpecification.fromJsonList(specifications);
  }

  Future<MerchantCategoryRate> loadCategoryRate(String categoryId) async {
    final encodedId = Uri.encodeComponent(categoryId);
    final results = await Future.wait([
      _getJson('/product/category/get/commission/percentage/$encodedId'),
      _getJson('/product/category/findByCategoryId/$encodedId'),
    ]);
    final commission = _unwrap(results[0]);
    final vat = _unwrap(results[1]);
    return MerchantCategoryRate(
      commissionPercentage: _percentage(
        commission is Map
            ? _firstValue(commission, const [
                'commissionPercentage',
                'percentage',
                'rate',
              ])
            : commission,
      ),
      localTradeVat: vat is Map ? _percentage(vat['localTradeVat']) : null,
      crossborderTradeVat: vat is Map
          ? _percentage(vat['crossborderTradeVat'])
          : null,
    );
  }

  Future<Map<String, dynamic>> submitProduct(Map<String, dynamic> payload) {
    return _postJson('/product/goods/seller/add', payload);
  }

  Future<Map<String, dynamic>> updateDraft(
    String id,
    Map<String, dynamic> payload,
  ) {
    return _putJson('/product/goods/seller/draftsUpdateGoodsInfoById', {
      ...payload,
      'id': id,
    });
  }

  Future<Map<String, dynamic>> submitDraftForReview(
    String id,
    Map<String, dynamic> payload,
  ) {
    return _putJson('/product/goods/seller/updateById', {...payload, 'id': id});
  }

  Future<String> uploadProductImage(PickedUpload upload) async {
    return _uploadProductAsset(upload, assetLabel: '图片');
  }

  Future<String> uploadProductVideo(PickedUpload upload) async {
    return _uploadProductAsset(upload, assetLabel: '视频');
  }

  Future<String> _uploadProductAsset(
    PickedUpload upload, {
    required String assetLabel,
  }) async {
    final bytes = upload.bytes;
    if (bytes == null || bytes.isEmpty) {
      throw MerchantApiException('$assetLabel ${upload.name} 没有可上传的数据');
    }
    final request = http.MultipartRequest(
      'POST',
      Uri.parse(
        '$_base/admin/ums/seller/create/object/product-pic-bucket/product_pic',
      ),
    );
    request.headers.addAll({..._headers}..remove('Content-Type'));
    request.files.add(
      http.MultipartFile.fromBytes(
        'object',
        bytes,
        filename: upload.name.replaceAll(RegExp(r'[\r\n"]'), ''),
        contentType: _mediaType(upload.name),
      ),
    );
    final streamed = await _client
        .send(request)
        .timeout(const Duration(seconds: 60));
    final response = await http.Response.fromStream(streamed);
    final payload = _parseResponse(response);
    final data = _unwrap(payload);
    if (data is String && data.trim().isNotEmpty) return data.trim();
    if (data is Map) {
      final url = _firstText([data['url'], data['imgUrl'], data['path']]);
      if (url.isNotEmpty) return url;
    }
    throw MerchantApiException('$assetLabel上传接口未返回 URL');
  }

  Future<List<MerchantProductSummary>> _loadProductPage(
    String path, {
    required int page,
    required int pageSize,
    required String titleKeyword,
    bool pendingReview = false,
  }) async {
    final payload = await _getJson(
      path,
      query: {
        'pageNum': '$page',
        'pageSize': '$pageSize',
        'titleKeyword': titleKeyword,
        'timeType': '0',
        'sIndex': '0',
      },
    );
    final data = _unwrap(payload);
    if (data is! Map) return const [];
    final records = data['records'];
    if (records is! List) return const [];
    return records.whereType<Map>().map((item) {
      final values = item.cast<String, dynamic>();
      final minPrice = _text(values['minPrice']);
      final maxPrice = _text(values['maxPrice']);
      final price = minPrice.isNotEmpty && maxPrice.isNotEmpty
          ? '$minPrice - $maxPrice'
          : _firstText([values['price'], minPrice, maxPrice]);
      final examineStatus = _text(values['examineStatus']);
      final stage = pendingReview
          ? switch (examineStatus) {
              '1' => '平台审核',
              '3' => '审核未通过',
              '4' => '已撤销审核',
              _ => '等待审核',
            }
          : null;
      return MerchantProductSummary(
        id: _text(values['id']),
        title: _firstText([
          values['goodTitle'],
          values['title'],
          values['productName'],
          '未命名商品',
        ]),
        sku: _firstText([
          values['tsin'],
          values['fnsku'],
          values['goodCode'],
          values['skuCode'],
        ]),
        category: _firstText([
          values['categoryName'],
          values['categoryPath'],
          values['category'],
        ]),
        price: price.isEmpty ? '-' : '¥$price',
        stock: _number(values['stock']),
        time: _firstText([
          values['updateTime'],
          values['createTime'],
          values['submitExamineTime'],
        ]),
        imageUrl: _firstText([values['mainPictureUrl'], values['picture']]),
        reviewStage: stage,
      );
    }).toList();
  }

  Future<Map<String, dynamic>> _getJson(
    String path, {
    Map<String, String>? query,
  }) async {
    final uri = Uri.parse('$_base$path').replace(queryParameters: query);
    try {
      final response = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 30));
      return _parseResponse(response);
    } on MerchantApiException {
      rethrow;
    } on Object catch (error) {
      throw MerchantApiException('商户接口请求失败：$error');
    }
  }

  Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _client
          .post(
            Uri.parse('$_base$path'),
            headers: _headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 60));
      return _parseResponse(response);
    } on MerchantApiException {
      rethrow;
    } on Object catch (error) {
      throw MerchantApiException('商户接口请求失败：$error');
    }
  }

  Future<Map<String, dynamic>> _putJson(
    String path,
    Map<String, dynamic> payload,
  ) async {
    try {
      final response = await _client
          .put(
            Uri.parse('$_base$path'),
            headers: _headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 60));
      return _parseResponse(response);
    } on MerchantApiException {
      rethrow;
    } on Object catch (error) {
      throw MerchantApiException('商户接口请求失败：$error');
    }
  }

  Map<String, dynamic> _parseResponse(http.Response response) {
    Map<String, dynamic> payload;
    try {
      payload =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } on Object {
      throw MerchantApiException('商户接口返回了无法识别的响应（HTTP ${response.statusCode}）');
    }
    final code = int.tryParse(_text(payload['code']));
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        (code != null && code != 0)) {
      throw MerchantApiException(
        '${_firstText([payload['msg'], payload['message'], payload['error_description'], '商户接口返回错误'])}（HTTP ${response.statusCode}${code == null ? '' : '，code $code'}）',
      );
    }
    return payload;
  }

  Object? _unwrap(Map<String, dynamic> payload) {
    if (payload.containsKey('data')) return payload['data'];
    return payload;
  }

  static void _flattenCategory(
    Object? raw,
    String parentPath,
    List<MerchantCategory> output,
  ) {
    if (raw is! Map) return;
    final values = raw.cast<String, dynamic>();
    final id = _text(values['id']);
    final name = _firstText([
      values['cnName'],
      values['name'],
      values['enName'],
    ]);
    final path = parentPath.isEmpty ? name : '$parentPath > $name';
    final children = values['children'];
    if (id.isNotEmpty &&
        name.isNotEmpty &&
        (children is! List || children.isEmpty)) {
      output.add(MerchantCategory(id: id, path: path));
    }
    if (children is List) {
      for (final child in children) {
        _flattenCategory(child, path, output);
      }
    }
  }

  static String _firstText(List<Object?> values) {
    for (final value in values) {
      final text = _text(value).trim();
      if (text.isNotEmpty && text != 'null') return text;
    }
    return '';
  }

  static String _text(Object? value) => value?.toString() ?? '';

  static double? _percentage(Object? value) {
    final text = _text(value).replaceAll('%', '').trim();
    if (text.isEmpty || text == 'null') return null;
    final number = double.tryParse(text);
    return number != null && number.isFinite ? number : null;
  }

  static Object? _firstValue(Map<Object?, Object?> values, List<String> keys) {
    for (final key in keys) {
      if (values.containsKey(key)) return values[key];
    }
    return null;
  }

  static double _number(Object? value) {
    return double.tryParse(_text(value)) ?? 0;
  }

  static http.MediaType _mediaType(String name) {
    final lower = name.toLowerCase();
    return switch (lower) {
      _ when lower.endsWith('.png') => http.MediaType('image', 'png'),
      _ when lower.endsWith('.webp') => http.MediaType('image', 'webp'),
      _ when lower.endsWith('.gif') => http.MediaType('image', 'gif'),
      _ when lower.endsWith('.mp4') => http.MediaType('video', 'mp4'),
      _ when lower.endsWith('.mov') => http.MediaType('video', 'quicktime'),
      _ when lower.endsWith('.webm') => http.MediaType('video', 'webm'),
      _ when lower.endsWith('.avi') => http.MediaType('video', 'x-msvideo'),
      _ when lower.endsWith('.rmvb') => http.MediaType(
        'application',
        'vnd.rn-realmedia-vbr',
      ),
      _ => http.MediaType('image', 'jpeg'),
    };
  }
}
