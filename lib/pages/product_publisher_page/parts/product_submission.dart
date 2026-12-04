part of '../product_publisher_page.dart';

extension _ProductPublisherSubmission on _ProductPublisherPageState {
  Future<void> _saveDraft() async {
    await _submitProduct(isDraft: true);
  }

  Future<void> _publish() async {
    if (widget.draftId == null) {
      _showMessage('请先保存草稿，再前往草稿箱提交发布');
      return;
    }
    await _submitProduct(isDraft: false);
  }

  Future<void> _submitProduct({required bool isDraft}) async {
    if (_isSubmitting) return;
    final isEditingDraft = widget.draftId != null;
    if (!isDraft && !isEditingDraft && !_isAnalysisComplete) {
      _showMessage('请先完成 AI 分析');
      return;
    }
    if (widget.activeStore == null) {
      _showMessage('请先登录并选择店铺');
      widget.onOpenStoreSwitcher?.call();
      return;
    }
    final productState = _productFormKey.currentState;
    if (productState == null) {
      _showMessage('商品表单尚未准备好');
      return;
    }
    final initialSnapshot = productState.toPublishSnapshot();
    _updateState(() => _isSubmitting = true);
    try {
      final publishingStore =
          await widget.onEnsureActiveStore?.call() ?? widget.activeStore!;
      final service = _merchantService(publishingStore);
      var categories = _categories;
      var brands = _brands;
      if (categories.isEmpty || brands.isEmpty) {
        final catalogs = await Future.wait([
          service.loadCategories(),
          service.loadBrands(),
        ]);
        categories = catalogs[0] as List<MerchantCategory>;
        brands = catalogs[1] as List<MerchantBrand>;
      }
      final category = _findCategory(categories, initialSnapshot.categoryPath);
      if (category == null && !isDraft) {
        throw const FormatException('未匹配到真实平台分类，请重新选择商品分类');
      }
      final services = category == null
          ? const <Map<String, dynamic>>[]
          : await service.loadCategoryServices(category.id);
      final platformAttributes = category == null
          ? const <Map<String, dynamic>>[]
          : await service.loadCategoryAttributes(category.id);
      final categorySpecification = category == null
          ? null
          : await service.loadCategorySpecification(category.id);
      // Only originals inspected for English/no text may be added automatically.
      final uploads = _verifiedSourceUploads
          .where((file) => file.isImage && file.bytes != null)
          .toList();
      final uploadedUrls = <String>[];
      for (final file in uploads.take(12)) {
        uploadedUrls.add(await service.uploadProductImage(file));
      }
      final carousel = [
        ...uploadedUrls.take(5),
        ...initialSnapshot.mediaImageUrls,
      ];
      final details = [
        ...uploadedUrls.skip(5),
        ...initialSnapshot.detailImageUrls,
      ];
      final uploadedSkuImages = <String>[];
      for (final image in productState.skuSpecImages) {
        if (image == null) {
          uploadedSkuImages.add('');
          continue;
        }
        final existingUrl = image.previewUrl?.trim() ?? '';
        if (existingUrl.isNotEmpty) {
          uploadedSkuImages.add(existingUrl);
          continue;
        }
        uploadedSkuImages.add(await service.uploadProductImage(image));
      }
      final snapshot = productState.toPublishSnapshot(
        categorySpecification: categorySpecification,
        uploadedSkuImageUrls: uploadedSkuImages,
      );
      final payload = MerchantPublishMapper.build(
        product: snapshot,
        categories: categories,
        brands: brands,
        carouselImages: carousel.toSet().toList(),
        detailImages: details.toSet().toList(),
        services: services,
        platformAttributes: platformAttributes,
        isDraft: isDraft,
      );
      final response = isEditingDraft
          ? isDraft
                ? await service.updateDraft(widget.draftId!, payload)
                : await service.submitDraftForReview(widget.draftId!, payload)
          : await service.submitProduct(payload);
      final message = _merchantMessage(response, isDraft);
      if (mounted) {
        _showMessage(message);
        if (isDraft && !isEditingDraft) widget.onDraftSaved?.call();
      }
    } on Object catch (error) {
      if (mounted) _showMessage(error.toString());
    } finally {
      if (mounted) _updateState(() => _isSubmitting = false);
    }
  }

  MerchantCategory? _findCategory(
    List<MerchantCategory> categories,
    String selected,
  ) {
    final normalized = selected.trim().toLowerCase();
    for (final category in categories) {
      if (category.path.trim().toLowerCase() == normalized) return category;
    }
    return null;
  }

  String _merchantMessage(Map<String, dynamic> response, bool isDraft) {
    final message = response['msg']?.toString().trim() ?? '';
    if (message.isNotEmpty) return message;
    if (isDraft) return '草稿已保存到商家后台';
    return widget.draftId == null ? '商品已提交到商家后台' : '商品已提交审核';
  }

  MerchantApiService _merchantService(SellerSession session) {
    return widget.merchantApiFactory?.call(session) ??
        MerchantApiService(session: session);
  }

  Future<MerchantCategoryRate> _loadCategoryRate(String categoryId) async {
    final store = widget.activeStore;
    if (store == null) {
      throw const MerchantApiException('请先登录并选择店铺');
    }
    final session = await widget.onEnsureActiveStore?.call() ?? store;
    return _merchantService(session).loadCategoryRate(categoryId);
  }

  Future<MerchantCategorySpecification?> _loadCategorySpecification(
    String categoryId,
  ) async {
    final store = widget.activeStore;
    if (store == null) {
      throw const MerchantApiException('请先登录并选择店铺');
    }
    final session = await widget.onEnsureActiveStore?.call() ?? store;
    return _merchantService(session).loadCategorySpecification(categoryId);
  }
}
