import 'package:material_ui/material_ui.dart';

import '../models/ai_optimization.dart';
import '../l10n/app_localizations.dart';
import '../services/media/file_upload.dart';
import '../services/media/upload_types.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

const _otherInfoTargets = [
  AiEditTarget.units,
  AiEditTarget.weightDimensions,
  AiEditTarget.services,
  AiEditTarget.domesticTransport,
  AiEditTarget.crossBorderTransport,
  AiEditTarget.afterSale,
  AiEditTarget.compliance,
  AiEditTarget.linkedCodes,
  AiEditTarget.sourcesAndPricing,
];

class OtherInfoTab extends StatefulWidget {
  const OtherInfoTab({
    super.key,
    required this.selectedAiTarget,
    required this.onAiTargetSelected,
    this.hasSelectedAiTarget = true,
    this.aiControlLocked = false,
    this.onAiTargetCleared,
    required this.resetRun,
    required this.optimizationRevision,
    required this.optimizationKind,
    required this.onMessage,
  });

  final AiEditTarget selectedAiTarget;
  final AiTargetSelected onAiTargetSelected;
  final bool hasSelectedAiTarget;
  final bool aiControlLocked;
  final VoidCallback? onAiTargetCleared;
  final int resetRun;
  final int optimizationRevision;
  final AiOptimizationKind? optimizationKind;
  final ValueChanged<String> onMessage;

  @override
  State<OtherInfoTab> createState() => _OtherInfoTabState();
}

class _OtherInfoTabState extends State<OtherInfoTab> {
  final _weightController = TextEditingController();
  final _lengthController = TextEditingController();
  final _widthController = TextEditingController();
  final _heightController = TextEditingController();
  final _maxOrderController = TextEditingController();
  final _memberLimitController = TextEditingController();
  final _afterSaleController = TextEditingController();
  final _certificateController = TextEditingController();
  final _licenseController = TextEditingController();
  final _erpController = TextEditingController();
  final _supplierController = TextEditingController();
  final _hsCodeController = TextEditingController();
  final _platformCodeController = TextEditingController();

  final List<_UnitRow> _unitRows = [];
  final List<_SourceRow> _sourceRows = [];
  final List<_PriceTierRow> _priceTiers = [];
  final List<PickedUpload> _certificateFiles = [];
  final Set<String> _complianceCategories = {};

  String? _baseUnit = 'PCS';
  String _weightUnit = 'kg';
  String _dimensionUnit = 'cm';
  String _preSale = '否';
  String _shippingTime = '当天发货';
  String _inventoryMode = '付款减库存';
  bool _domestic = true;
  bool _onlinePayment = true;
  bool _cashOnDelivery = false;
  bool _complianceExpanded = false;
  String _domesticShipping = '快递';
  String _domesticFreight = '包邮';
  String _firstLeg = '上门提货';
  String _firstFreight = '按件计费';
  String _middleLeg = '空运';
  String _middleFreight = '空运标准';
  String _lastLeg = '当地快递';
  String _lastFreight = '按件计费';
  String _dangerousGoods = '非危险品';
  String _exportCompliance = '不适用';

  @override
  void initState() {
    super.initState();
    _sourceRows.add(_SourceRow());
  }

  @override
  void didUpdateWidget(covariant OtherInfoTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.resetRun != oldWidget.resetRun) {
      _clearAll();
    }
  }

  @override
  void dispose() {
    _weightController.dispose();
    _lengthController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _maxOrderController.dispose();
    _memberLimitController.dispose();
    _afterSaleController.dispose();
    _certificateController.dispose();
    _licenseController.dispose();
    _erpController.dispose();
    _supplierController.dispose();
    _hsCodeController.dispose();
    _platformCodeController.dispose();
    _disposeRows();
    super.dispose();
  }

  void _disposeRows() {
    for (final row in _unitRows) {
      row.dispose();
    }
    for (final row in _sourceRows) {
      row.dispose();
    }
    for (final row in _priceTiers) {
      row.dispose();
    }
  }

  void _clearAll() {
    _weightController.clear();
    _lengthController.clear();
    _widthController.clear();
    _heightController.clear();
    _maxOrderController.clear();
    _memberLimitController.clear();
    _afterSaleController.clear();
    _certificateController.clear();
    _licenseController.clear();
    _erpController.clear();
    _supplierController.clear();
    _hsCodeController.clear();
    _platformCodeController.clear();
    _disposeRows();
    _unitRows.clear();
    _sourceRows
      ..clear()
      ..add(_SourceRow());
    _priceTiers.clear();
    _certificateFiles.clear();
    _complianceCategories.clear();
    _baseUnit = 'PCS';
    _weightUnit = 'kg';
    _dimensionUnit = 'cm';
    _preSale = '否';
    _shippingTime = '当天发货';
    _inventoryMode = '付款减库存';
    _domestic = true;
    _onlinePayment = true;
    _cashOnDelivery = false;
    _complianceExpanded = false;
    _domesticShipping = '快递';
    _domesticFreight = '包邮';
    _firstLeg = '上门提货';
    _firstFreight = '按件计费';
    _middleLeg = '空运';
    _middleFreight = '空运标准';
    _lastLeg = '当地快递';
    _lastFreight = '按件计费';
    _dangerousGoods = '非危险品';
    _exportCompliance = '不适用';
  }

  double get _volume {
    final length = double.tryParse(_lengthController.text) ?? 0;
    final width = double.tryParse(_widthController.text) ?? 0;
    final height = double.tryParse(_heightController.text) ?? 0;
    return length * width * height;
  }

  void _addUnitRow() {
    setState(() => _unitRows.add(_UnitRow()));
  }

  void _removeUnitRow(_UnitRow row) {
    setState(() {
      _unitRows.remove(row);
      row.dispose();
    });
  }

  void _addSource() {
    setState(() => _sourceRows.add(_SourceRow()));
  }

  void _removeSource(_SourceRow row) {
    setState(() {
      _sourceRows.remove(row);
      row.dispose();
    });
  }

  void _addPriceTier() {
    setState(() => _priceTiers.add(_PriceTierRow()));
  }

  void _removePriceTier(_PriceTierRow row) {
    setState(() {
      _priceTiers.remove(row);
      row.dispose();
    });
  }

  Future<void> _pickCertificates() async {
    final files = await pickUploadFiles(allowDocuments: true);
    if (!mounted || files.isEmpty) return;
    setState(() => _certificateFiles.addAll(files));
    widget.onMessage('已添加 ${files.length} 个资质文件');
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildAiTargetBar(),
        const SizedBox(height: 12),
        _buildUnitCard(),
        _buildWeightCard(),
        _buildServiceCard(),
        _buildTransportSettingsCard(),
        _buildTransportCards(),
        _buildAfterSaleCard(),
        _buildComplianceCard(),
        _buildLinkedCodesCard(),
        _buildSourcesCard(),
      ],
    );
  }

  Widget _buildAiTargetBar() {
    final target = widget.selectedAiTarget;
    return Container(
      key: const Key('other-ai-target-toolbar'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.purple50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE9D5FF)),
      ),
      child: LayoutBuilder(
        builder: (context, _) {
          final info = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                size: 15,
                color: AppColors.purple600,
              ),
              const SizedBox(width: 7),
              Text(
                context.tr('ui.ai_edit_scope', 'AI 编辑范围'),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: PopupMenuButton<AiEditTarget>(
                  key: const Key('other-ai-target-menu'),
                  tooltip: context.tr('ui.select_ai_edit_scope', '选择 AI 编辑范围'),
                  initialValue: target,
                  onSelected: (target) {
                    _selectAiTarget(target);
                  },
                  color: Colors.white,
                  surfaceTintColor: Colors.white,
                  itemBuilder: (context) => [
                    for (final option in _otherInfoTargets)
                      PopupMenuItem(
                        key: Key('other-ai-target-option-${option.name}'),
                        value: option,
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                context.localizeFallback(option.label),
                              ),
                            ),
                            if (option == target)
                              const Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: AppColors.purple600,
                              ),
                          ],
                        ),
                      ),
                  ],
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          context.localizeFallback(target.label),
                          key: const Key('selected-other-ai-target-label'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.purple700,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 3),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 15,
                        color: AppColors.purple600,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
          return info;
        },
      ),
    );
  }

  bool _isAiTarget(AiEditTarget target) =>
      widget.hasSelectedAiTarget && widget.selectedAiTarget == target;

  void _selectAiTarget(AiEditTarget target) {
    if (widget.aiControlLocked) {
      widget.onMessage('AI 正在处理当前编辑范围，请完成后再切换或取消');
      return;
    }
    if (_isAiTarget(target)) {
      widget.onAiTargetCleared?.call();
      return;
    }
    widget.onAiTargetSelected(target, const {});
  }

  void _showUnderDevelopment() {
    widget.onMessage('开发中，暂不开放');
  }

  Widget _lockedControl({required Key maskKey, required Widget child}) {
    return Semantics(
      enabled: false,
      child: Stack(
        children: [
          child,
          Positioned.fill(
            child: GestureDetector(
              key: maskKey,
              behavior: HitTestBehavior.opaque,
              onTap: _showUnderDevelopment,
              child: const MouseRegion(
                cursor: SystemMouseCursors.forbidden,
                child: ColoredBox(color: Colors.transparent),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _lockedSection({required Key maskKey, required Widget child}) {
    return _lockedControl(maskKey: maskKey, child: child);
  }

  Widget _buildUnitCard() {
    return TinyCard(
      selected: _isAiTarget(AiEditTarget.units),
      onTap: () => _selectAiTarget(AiEditTarget.units),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            '单位设置',
            icon: Icons.scale_outlined,
            small: true,
            trailing: AiEditTargetButton(
              key: const Key('ai-select-other-units'),
              selected: _isAiTarget(AiEditTarget.units),
              onTap: () => _selectAiTarget(AiEditTarget.units),
            ),
          ),
          const FieldLabel('基准单位', small: true, required: true),
          _lockedControl(
            maskKey: const Key('base-unit-disabled-mask'),
            child: AppSelect<String>(
              key: const Key('base-unit-select'),
              value: _baseUnit,
              small: true,
              hint: '请选择',
              items: const [DropdownMenuItem(value: 'PCS', child: Text('PCS'))],
              onChanged: null,
            ),
          ),
          const SizedBox(height: 8),
          const FieldLabel('上级单位 (换算关系：1 上级单位 = ? 基准单位)', small: true),
          Align(
            alignment: Alignment.centerLeft,
            child: _lockedControl(
              maskKey: const Key('add-parent-unit-disabled-mask'),
              child: AppButton(
                label: '添加上级单位',
                icon: Icons.add_rounded,
                onPressed: _addUnitRow,
                variant: AppButtonVariant.soft,
                small: true,
              ),
            ),
          ),
          for (final row in _unitRows) ...[
            const SizedBox(height: 8),
            _UnitEditor(row: row, onDelete: () => _removeUnitRow(row)),
          ],
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.amber50,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: AppColors.amber200),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 12,
                  color: AppColors.amber700,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    context.tr(
                      'ui.base_parent_unit_must',
                      '基准单位与上级单位中必须有一个单位和销售单位一致',
                    ),
                    style: const TextStyle(
                      color: AppColors.amber700,
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeightCard() {
    return TinyCard(
      selected: _isAiTarget(AiEditTarget.weightDimensions),
      onTap: () => _selectAiTarget(AiEditTarget.weightDimensions),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            '重量 & 尺寸',
            icon: Icons.straighten_rounded,
            small: true,
            trailing: AiEditTargetButton(
              key: const Key('ai-select-other-weight-dimensions'),
              selected: _isAiTarget(AiEditTarget.weightDimensions),
              onTap: () => _selectAiTarget(AiEditTarget.weightDimensions),
            ),
          ),
          Text(
            context.tr(
              'ui.enter_product_weight_packed',
              '请填写商品重量（以销售单位）的重量和包装后尺寸，用于计算运费和仓储费用',
            ),
            style: const TextStyle(
              color: AppColors.textFaint,
              fontSize: 10,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const FieldLabel('重量单位', small: true),
                    AppSelect<String>(
                      value: _weightUnit,
                      small: true,
                      items: const [
                        DropdownMenuItem(value: 'kg', child: Text('kg')),
                        DropdownMenuItem(value: 'g', child: Text('g')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _weightUnit = value);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const FieldLabel('重量', small: true),
                    AppTextField(
                      controller: _weightController,
                      small: true,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final fields = [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const FieldLabel('尺寸单位', small: true),
                    AppSelect<String>(
                      value: _dimensionUnit,
                      small: true,
                      items: const [
                        DropdownMenuItem(value: 'cm', child: Text('cm')),
                        DropdownMenuItem(value: 'inch', child: Text('inch')),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _dimensionUnit = value);
                        }
                      },
                    ),
                  ],
                ),
                _dimensionField('长', _lengthController),
                _dimensionField('宽', _widthController),
                _dimensionField('高', _heightController),
              ];
              if (constraints.maxWidth >= 500) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < fields.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(child: fields[i]),
                    ],
                  ],
                );
              }
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final field in fields)
                    SizedBox(
                      width: (constraints.maxWidth - 8) / 2,
                      child: field,
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.gray50,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: AppColors.gray100),
            ),
            child: Row(
              children: [
                Text(
                  context.tr('ui.volume', '体积：'),
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
                Text(
                  '${_volume > 0 ? _volume.toStringAsFixed(1) : '0'} $_dimensionUnit³',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dimensionField(String label, TextEditingController controller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label, small: true),
        AppTextField(
          controller: controller,
          small: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
        ),
      ],
    );
  }

  Widget _buildServiceCard() {
    return TinyCard(
      key: const Key('other-services-card'),
      selected: _isAiTarget(AiEditTarget.services),
      onTap: () => _selectAiTarget(AiEditTarget.services),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            '服务与承诺',
            icon: Icons.handshake_outlined,
            small: true,
            trailing: AiEditTargetButton(
              key: const Key('ai-select-other-services'),
              selected: _isAiTarget(AiEditTarget.services),
              onTap: () => _selectAiTarget(AiEditTarget.services),
            ),
          ),
          ResponsiveFieldGrid(
            spacing: 12,
            runSpacing: 8,
            breakpoint: 520,
            children: [
              _smallSelectField(
                '是否预售',
                _preSale,
                const ['否', '是'],
                (value) => setState(() => _preSale = value),
                required: true,
              ),
              _smallSelectField(
                '承诺发货时间',
                _shippingTime,
                const ['当天发货', '24小时内发货', '48小时内发货'],
                (value) => setState(() => _shippingTime = value),
                required: true,
              ),
              _smallSelectField(
                '库存计件',
                _inventoryMode,
                const ['付款减库存', '下单减库存'],
                (value) => setState(() => _inventoryMode = value),
                required: true,
              ),
            ],
          ),
          const SizedBox(height: 8),
          ResponsiveFieldGrid(
            spacing: 12,
            runSpacing: 8,
            breakpoint: 520,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('订单商品最大数量', small: true, required: true),
                  AppTextField(
                    controller: _maxOrderController,
                    small: true,
                    keyboardType: TextInputType.number,
                  ),
                  const HelpText('"0" 表示不限购', small: true),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('会员限购数量', small: true),
                  AppTextField(
                    controller: _memberLimitController,
                    small: true,
                    keyboardType: TextInputType.number,
                  ),
                  const HelpText('必须大于或等于订单限购数量，默认不限购', small: true),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTransportSettingsCard() {
    final target = _domestic
        ? AiEditTarget.domesticTransport
        : AiEditTarget.crossBorderTransport;
    return TinyCard(
      key: const Key('other-transport-settings-card'),
      selected: _isAiTarget(target),
      onTap: () => _selectAiTarget(target),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('运输与支付', icon: Icons.route_outlined, small: true),
          ResponsiveFieldGrid(
            spacing: 20,
            runSpacing: 10,
            breakpoint: 620,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('运输类型', small: true, required: true),
                  Wrap(
                    spacing: 16,
                    runSpacing: 5,
                    children: [
                      _ChoiceCircle<bool>(
                        key: const Key('transport-type-domestic'),
                        label: '国内',
                        value: true,
                        selected: _domestic,
                        onTap: () {
                          setState(() => _domestic = true);
                          _selectAiTarget(AiEditTarget.domesticTransport);
                        },
                      ),
                      _ChoiceCircle<bool>(
                        key: const Key('transport-type-cross-border'),
                        label: '跨境',
                        value: false,
                        selected: !_domestic,
                        onTap: () {
                          setState(() => _domestic = false);
                          _selectAiTarget(AiEditTarget.crossBorderTransport);
                        },
                      ),
                    ],
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FieldLabel(
                    '付款方式 ${_domestic ? '(国内)' : '(跨境)'}',
                    small: true,
                    required: true,
                  ),
                  Wrap(
                    spacing: 16,
                    runSpacing: 5,
                    children: [
                      _ChoiceSquare(
                        key: const Key('payment-online'),
                        label: '线上支付',
                        selected: _onlinePayment,
                        onTap: () {
                          setState(() => _onlinePayment = !_onlinePayment);
                        },
                      ),
                      _ChoiceSquare(
                        key: const Key('payment-cash-on-delivery'),
                        label: '货到付款',
                        selected: _cashOnDelivery,
                        onTap: () {
                          setState(() => _cashOnDelivery = !_cashOnDelivery);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTransportCards() {
    final domestic = _DomesticTransportCard(
      key: const Key('other-domestic-transport-card'),
      enabled: _domestic,
      selected: _isAiTarget(AiEditTarget.domesticTransport),
      onTap: () => _selectAiTarget(AiEditTarget.domesticTransport),
      shipping: _domesticShipping,
      freight: _domesticFreight,
      onShippingChanged: (value) {
        setState(() => _domesticShipping = value);
      },
      onFreightChanged: (value) {
        setState(() => _domesticFreight = value);
      },
    );
    final crossBorder = _CrossBorderTransportCard(
      key: const Key('other-cross-border-transport-card'),
      enabled: !_domestic,
      selected: _isAiTarget(AiEditTarget.crossBorderTransport),
      onTap: () => _selectAiTarget(AiEditTarget.crossBorderTransport),
      firstLeg: _firstLeg,
      firstFreight: _firstFreight,
      middleLeg: _middleLeg,
      middleFreight: _middleFreight,
      lastLeg: _lastLeg,
      lastFreight: _lastFreight,
      onFirstLegChanged: (value) => setState(() => _firstLeg = value),
      onFirstFreightChanged: (value) {
        setState(() => _firstFreight = value);
      },
      onMiddleLegChanged: (value) => setState(() => _middleLeg = value),
      onMiddleFreightChanged: (value) {
        setState(() => _middleFreight = value);
      },
      onLastLegChanged: (value) => setState(() => _lastLeg = value),
      onLastFreightChanged: (value) {
        setState(() => _lastFreight = value);
      },
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 620) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: domestic),
                const SizedBox(width: 12),
                Expanded(child: crossBorder),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            children: [domestic, const SizedBox(height: 12), crossBorder],
          ),
        );
      },
    );
  }

  Widget _buildAfterSaleCard() {
    return TinyCard(
      key: const Key('ai-target-after-sale'),
      selected: _isAiTarget(AiEditTarget.afterSale),
      onTap: () => _selectAiTarget(AiEditTarget.afterSale),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            '售后服务承诺',
            icon: Icons.shield_outlined,
            small: true,
            trailing: AiEditTargetButton(
              key: const Key('ai-select-other-after-sale'),
              selected: _isAiTarget(AiEditTarget.afterSale),
              onTap: () => _selectAiTarget(AiEditTarget.afterSale),
            ),
          ),
          AppTextField(
            controller: _afterSaleController,
            hint: '例：支持7天无理由退换货、质量问题包退包换等',
            maxLines: 3,
            height: 80,
          ),
        ],
      ),
    );
  }

  Widget _buildComplianceCard() {
    const categories = [
      '食品',
      '化妆品',
      '医疗器械',
      '电子产品 (CCC)',
      '儿童玩具',
      '保健品',
      '农药/化工',
      '其他',
    ];
    return _lockedSection(
      maskKey: const Key('other-compliance-disabled-mask'),
      child: TinyCard(
        key: const Key('other-compliance-card'),
        selected: _isAiTarget(AiEditTarget.compliance),
        onTap: () => _selectAiTarget(AiEditTarget.compliance),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () {
                setState(() => _complianceExpanded = !_complianceExpanded);
              },
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 15,
                      color: AppColors.purple,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        context.tr('ui.product_compliance', '特殊商品合规'),
                        style: const TextStyle(
                          color: AppColors.gray700,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    AiEditTargetButton(
                      key: const Key('ai-select-other-compliance'),
                      selected: _isAiTarget(AiEditTarget.compliance),
                      onTap: () => _selectAiTarget(AiEditTarget.compliance),
                    ),
                    const SizedBox(width: 6),
                    AnimatedRotation(
                      turns: _complianceExpanded ? 0.25 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: const Icon(
                        Icons.chevron_right_rounded,
                        size: 17,
                        color: AppColors.textFaint,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedCrossFade(
              firstChild: const SizedBox(width: double.infinity),
              secondChild: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppDivider(color: AppColors.gray100),
                    const SizedBox(height: 12),
                    const FieldLabel('合规类别（可多选）', small: true),
                    Wrap(
                      spacing: 8,
                      runSpacing: 7,
                      children: [
                        for (final category in categories)
                          _ComplianceOption(
                            label: category,
                            selected: _complianceCategories.contains(category),
                            onTap: () {
                              setState(() {
                                if (!_complianceCategories.add(category)) {
                                  _complianceCategories.remove(category);
                                }
                              });
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ResponsiveFieldGrid(
                      spacing: 12,
                      runSpacing: 8,
                      breakpoint: 500,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const FieldLabel('合规证书编号', small: true),
                            AppTextField(
                              controller: _certificateController,
                              small: true,
                              hint: '例: CCC-2026-XXXXX',
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const FieldLabel('许可证号', small: true),
                            AppTextField(
                              controller: _licenseController,
                              small: true,
                              hint: '例: 食品经营许可证编号',
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const FieldLabel('资质证明文件', small: true),
                    DashedBorderBox(
                      onTap: _pickCertificates,
                      color: AppColors.gray300,
                      radius: 8,
                      child: Column(
                        children: [
                          const Icon(
                            Icons.cloud_upload_outlined,
                            size: 18,
                            color: AppColors.purple,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            context.tr(
                              'ui.upload_qualification_3f2a39',
                              '点击上传资质文件（JPG、PDF，最多5个）',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_certificateFiles.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final file in _certificateFiles)
                            InputChip(
                              label: Text(file.name),
                              avatar: const Icon(
                                Icons.description_outlined,
                                size: 14,
                              ),
                              onDeleted: () {
                                setState(() => _certificateFiles.remove(file));
                              },
                              deleteIcon: const Icon(Icons.close, size: 13),
                              labelStyle: const TextStyle(fontSize: 10),
                              visualDensity: VisualDensity.compact,
                              side: const BorderSide(color: AppColors.border),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    ResponsiveFieldGrid(
                      spacing: 12,
                      runSpacing: 8,
                      breakpoint: 500,
                      children: [
                        _smallSelectField('危险品标识', _dangerousGoods, const [
                          '非危险品',
                          '含锂电池',
                          '易燃液体',
                          '腐蚀性物质',
                          '磁性物质',
                          '其他危险品',
                        ], (value) => setState(() => _dangerousGoods = value)),
                        _smallSelectField(
                          '出口合规认证',
                          _exportCompliance,
                          const [
                            '不适用',
                            'FDA 认证',
                            'CE 认证',
                            'RoHS 认证',
                            'MSDS 报告',
                            '其他',
                          ],
                          (value) => setState(() => _exportCompliance = value),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    InlineHint(
                      background: AppColors.amber50,
                      border: AppColors.amber200,
                      padding: const EdgeInsets.all(10),
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 1),
                              child: Icon(
                                Icons.error_outline_rounded,
                                size: 13,
                                color: AppColors.amber,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                context.tr(
                                  'other.compliance_notice',
                                  '特殊商品需提供相关资质证明，请确保商品符合目标市场的法律法规。如涉及食品、化妆品、医疗器械等，请上传相关许可证。',
                                ),
                                style: const TextStyle(
                                  color: AppColors.textMuted,
                                  fontSize: 11,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              crossFadeState: _complianceExpanded
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 220),
              sizeCurve: Curves.easeOut,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLinkedCodesCard() {
    return _lockedSection(
      maskKey: const Key('other-linked-codes-disabled-mask'),
      child: TinyCard(
        key: const Key('other-linked-codes-card'),
        selected: _isAiTarget(AiEditTarget.linkedCodes),
        onTap: () => _selectAiTarget(AiEditTarget.linkedCodes),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(
              '关联编码 (外部系统)',
              icon: Icons.link_rounded,
              small: true,
              trailing: AiEditTargetButton(
                key: const Key('ai-select-other-linked-codes'),
                selected: _isAiTarget(AiEditTarget.linkedCodes),
                onTap: () => _selectAiTarget(AiEditTarget.linkedCodes),
              ),
            ),
            ResponsiveFieldGrid(
              spacing: 8,
              runSpacing: 8,
              breakpoint: 500,
              children: [
                _smallTextField(
                  'ERP 编码',
                  _erpController,
                  '例: ERP-20260526-001',
                ),
                _smallTextField(
                  '供应商编码',
                  _supplierController,
                  '例: SUP-CHN-00123',
                ),
                _smallTextField(
                  '海关编码 (HS Code)',
                  _hsCodeController,
                  '例: 8471.30.0100',
                ),
                _smallTextField(
                  '第三方平台编码',
                  _platformCodeController,
                  '例: PLAT-SKU-888001',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSourcesCard() {
    return TinyCard(
      selected: _isAiTarget(AiEditTarget.sourcesAndPricing),
      onTap: () => _selectAiTarget(AiEditTarget.sourcesAndPricing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(
                      Icons.storage_outlined,
                      size: 14,
                      color: AppColors.purple,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      context.tr('ui.sources', '来源'),
                      style: const TextStyle(
                        color: AppColors.gray700,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              AiEditTargetButton(
                key: const Key('ai-select-other-sources-pricing'),
                selected: _isAiTarget(AiEditTarget.sourcesAndPricing),
                onTap: () => _selectAiTarget(AiEditTarget.sourcesAndPricing),
              ),
              const SizedBox(width: 6),
              AppButton(
                label: '添加来源',
                icon: Icons.add_rounded,
                onPressed: _addSource,
                small: true,
              ),
            ],
          ),
          const SizedBox(height: 8),
          _SourceTable(rows: _sourceRows, onDelete: _removeSource),
          const SizedBox(height: 8),
          for (final tier in _priceTiers) ...[
            _PriceTierEditor(row: tier, onDelete: () => _removePriceTier(tier)),
            const SizedBox(height: 6),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton(
              label: '添加阶梯',
              icon: Icons.bar_chart_rounded,
              onPressed: _addPriceTier,
              variant: AppButtonVariant.outline,
              small: true,
            ),
          ),
          const HelpText('设置不同采购数量对应的价格，如未设置阶梯则统一使用采购价', small: true),
        ],
      ),
    );
  }

  Widget _smallSelectField(
    String label,
    String value,
    List<String> options,
    ValueChanged<String> onChanged, {
    bool required = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label, small: true, required: required),
        AppSelect<String>(
          value: value,
          small: true,
          items: [
            for (final option in options)
              DropdownMenuItem(
                value: option,
                child: Text(context.localizeFallback(option)),
              ),
          ],
          onChanged: (next) {
            if (next != null) onChanged(next);
          },
        ),
      ],
    );
  }

  Widget _smallTextField(
    String label,
    TextEditingController controller,
    String hint,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(label, small: true),
        AppTextField(controller: controller, small: true, hint: hint),
      ],
    );
  }
}

class _UnitRow {
  _UnitRow()
    : name = '',
      barcodeController = TextEditingController(),
      rateController = TextEditingController();

  String name;
  final TextEditingController barcodeController;
  final TextEditingController rateController;

  void dispose() {
    barcodeController.dispose();
    rateController.dispose();
  }
}

class _UnitEditor extends StatelessWidget {
  const _UnitEditor({required this.row, required this.onDelete});

  final _UnitRow row;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: AppSelect<String>(
            value: row.name.isEmpty ? null : row.name,
            hint: '单位名称',
            small: true,
            items: [
              DropdownMenuItem(
                value: '箱',
                child: Text(context.tr('ui.box', '箱')),
              ),
              DropdownMenuItem(
                value: '盒',
                child: Text(context.tr('ui.pack', '盒')),
              ),
              DropdownMenuItem(
                value: '套',
                child: Text(context.tr('ui.set', '套')),
              ),
              DropdownMenuItem(
                value: '包',
                child: Text(context.tr('ui.bag', '包')),
              ),
              DropdownMenuItem(
                value: '桶',
                child: Text(context.tr('ui.barrel', '桶')),
              ),
            ],
            onChanged: (value) => row.name = value ?? '',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 6,
          child: AppTextField(
            controller: row.barcodeController,
            small: true,
            hint: '条码',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: AppTextField(
            controller: row.rateController,
            small: true,
            hint: '换算(1=?)',
            keyboardType: TextInputType.number,
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          onPressed: onDelete,
          icon: const Icon(Icons.close_rounded, size: 15),
          color: AppColors.textFaint,
          tooltip: context.tr('common.delete', '删除'),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}

class _DomesticTransportCard extends StatelessWidget {
  const _DomesticTransportCard({
    super.key,
    required this.enabled,
    required this.selected,
    required this.onTap,
    required this.shipping,
    required this.freight,
    required this.onShippingChanged,
    required this.onFreightChanged,
  });

  final bool enabled;
  final bool selected;
  final VoidCallback onTap;
  final String shipping;
  final String freight;
  final ValueChanged<String> onShippingChanged;
  final ValueChanged<String> onFreightChanged;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: AnimatedOpacity(
          opacity: enabled ? 1 : 0.5,
          duration: const Duration(milliseconds: 180),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: cardDecoration(
              radius: 8,
              color: const Color(0xFFFAFBFC),
              borderColor: AppColors.border,
              selected: selected,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle(
                  '国内运输',
                  icon: Icons.local_shipping_outlined,
                  small: true,
                  margin: EdgeInsets.only(bottom: 12),
                  trailing: AiEditTargetButton(
                    key: const Key('ai-select-other-domestic-transport'),
                    selected: selected,
                    onTap: onTap,
                  ),
                ),
                IgnorePointer(
                  ignoring: !enabled,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const FieldLabel('运输方式', small: true, required: true),
                      AppSelect<String>(
                        value: shipping,
                        small: true,
                        items: [
                          DropdownMenuItem(
                            value: '快递',
                            child: Text(context.tr('ui.courier', '快递')),
                          ),
                          DropdownMenuItem(
                            value: '物流',
                            child: Text(context.tr('ui.freight', '物流')),
                          ),
                          DropdownMenuItem(
                            value: '自提',
                            child: Text(context.tr('ui.pickup', '自提')),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) onShippingChanged(value);
                        },
                      ),
                      const SizedBox(height: 8),
                      const FieldLabel('运费模板', small: true, required: true),
                      AppSelect<String>(
                        value: freight,
                        small: true,
                        items: [
                          DropdownMenuItem(
                            value: '包邮',
                            child: Text(context.tr('ui.free_shipping', '包邮')),
                          ),
                          DropdownMenuItem(
                            value: '按件计费',
                            child: Text(context.tr('ui.per_item', '按件计费')),
                          ),
                          DropdownMenuItem(
                            value: '按重量计费',
                            child: Text(context.tr('ui.by_weight', '按重量计费')),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) onFreightChanged(value);
                        },
                      ),
                      const SizedBox(height: 8),
                      InlineHint(
                        children: [
                          const InfoLine(
                            '全国包邮，无额外费用',
                            icon: Icons.check_circle_outline_rounded,
                            color: AppColors.green600,
                            fontSize: 11,
                          ),
                          InfoLine(
                            freight == '包邮' ? '预计送达 3-7天' : '按当前运费模板计算',
                            icon: Icons.schedule_rounded,
                            fontSize: 10,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CrossBorderTransportCard extends StatelessWidget {
  const _CrossBorderTransportCard({
    super.key,
    required this.enabled,
    required this.selected,
    required this.onTap,
    required this.firstLeg,
    required this.firstFreight,
    required this.middleLeg,
    required this.middleFreight,
    required this.lastLeg,
    required this.lastFreight,
    required this.onFirstLegChanged,
    required this.onFirstFreightChanged,
    required this.onMiddleLegChanged,
    required this.onMiddleFreightChanged,
    required this.onLastLegChanged,
    required this.onLastFreightChanged,
  });

  final bool enabled;
  final bool selected;
  final VoidCallback onTap;
  final String firstLeg;
  final String firstFreight;
  final String middleLeg;
  final String middleFreight;
  final String lastLeg;
  final String lastFreight;
  final ValueChanged<String> onFirstLegChanged;
  final ValueChanged<String> onFirstFreightChanged;
  final ValueChanged<String> onMiddleLegChanged;
  final ValueChanged<String> onMiddleFreightChanged;
  final ValueChanged<String> onLastLegChanged;
  final ValueChanged<String> onLastFreightChanged;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: AnimatedOpacity(
          opacity: enabled ? 1 : 0.5,
          duration: const Duration(milliseconds: 180),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: cardDecoration(
              radius: 8,
              color: const Color(0xFFFAFBFC),
              borderColor: AppColors.border,
              selected: selected,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle(
                  '跨境运输',
                  icon: Icons.directions_boat_outlined,
                  small: true,
                  margin: EdgeInsets.only(bottom: 12),
                  trailing: AiEditTargetButton(
                    key: const Key('ai-select-other-cross-border-transport'),
                    selected: selected,
                    onTap: onTap,
                  ),
                ),
                IgnorePointer(
                  ignoring: !enabled,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _CrossLeg(
                        title: '① 首程 (境内提货)',
                        method: firstLeg,
                        freight: firstFreight,
                        methods: const ['上门提货', '快递'],
                        freights: const ['按件计费', '按重量计费'],
                        info: '采购商承担运费',
                        days: '预计送达 1-3天',
                        onMethodChanged: onFirstLegChanged,
                        onFreightChanged: onFirstFreightChanged,
                      ),
                      const SizedBox(height: 10),
                      _CrossLeg(
                        title: '② 中程 (跨境运输 / 头程)',
                        method: middleLeg,
                        freight: middleFreight,
                        methods: const ['空运', '海运', '陆运'],
                        freights: const ['空运标准', '海运标准'],
                        info: '适合高价值、时效敏感商品',
                        days: '预计送达 7-15天',
                        onMethodChanged: onMiddleLegChanged,
                        onFreightChanged: onMiddleFreightChanged,
                      ),
                      const SizedBox(height: 10),
                      _CrossLeg(
                        title: '③ 尾程 (海外派送)',
                        method: lastLeg,
                        freight: lastFreight,
                        methods: const ['当地快递', '邮政'],
                        freights: const ['按件计费', '按重量计费'],
                        info: '派送件数计算运费',
                        days: '预计送达 3-7天',
                        onMethodChanged: onLastLegChanged,
                        onFreightChanged: onLastFreightChanged,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CrossLeg extends StatelessWidget {
  const _CrossLeg({
    required this.title,
    required this.method,
    required this.freight,
    required this.methods,
    required this.freights,
    required this.info,
    required this.days,
    required this.onMethodChanged,
    required this.onFreightChanged,
  });

  final String title;
  final String method;
  final String freight;
  final List<String> methods;
  final List<String> freights;
  final String info;
  final String days;
  final ValueChanged<String> onMethodChanged;
  final ValueChanged<String> onFreightChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.localizeFallback(title),
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 10,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('运输方式', small: true, required: true),
                  AppSelect<String>(
                    value: method,
                    small: true,
                    items: [
                      for (final option in methods)
                        DropdownMenuItem(
                          value: option,
                          child: Text(context.localizeFallback(option)),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) onMethodChanged(value);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('运费模板', small: true, required: true),
                  AppSelect<String>(
                    value: freight,
                    small: true,
                    items: [
                      for (final option in freights)
                        DropdownMenuItem(
                          value: option,
                          child: Text(context.localizeFallback(option)),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) onFreightChanged(value);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 2,
          children: [
            InfoLine(
              info,
              icon: Icons.check_circle_outline_rounded,
              color: AppColors.green600,
              fontSize: 10,
            ),
            InfoLine(days, icon: Icons.schedule_rounded, fontSize: 10),
          ],
        ),
      ],
    );
  }
}

class _ChoiceCircle<T> extends StatelessWidget {
  const _ChoiceCircle({
    super.key,
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final T value;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 14,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? AppColors.purple600 : AppColors.gray300,
                ),
              ),
              child: selected
                  ? const DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.purple600,
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 4),
            Text(
              context.localizeFallback(label),
              style: TextStyle(
                color: selected ? AppColors.purple600 : AppColors.textMuted,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoiceSquare extends StatelessWidget {
  const _ChoiceSquare({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: selected ? AppColors.purple600 : Colors.white,
                borderRadius: BorderRadius.circular(3),
                border: Border.all(
                  color: selected ? AppColors.purple600 : AppColors.gray300,
                ),
              ),
              child: selected
                  ? const Icon(
                      Icons.check_rounded,
                      size: 11,
                      color: Colors.white,
                    )
                  : null,
            ),
            const SizedBox(width: 4),
            Text(
              context.localizeFallback(label),
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComplianceOption extends StatelessWidget {
  const _ComplianceOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? AppColors.purple50 : Colors.white,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: selected ? AppColors.purple : AppColors.gray200,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              size: 13,
              color: selected ? AppColors.purple600 : AppColors.textFaint,
            ),
            const SizedBox(width: 4),
            Text(
              context.localizeFallback(label),
              style: TextStyle(
                color: selected ? AppColors.purple700 : AppColors.textMuted,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourceRow {
  _SourceRow()
    : nameController = TextEditingController(),
      urlController = TextEditingController(),
      priceController = TextEditingController(),
      updaterController = TextEditingController(),
      timeController = TextEditingController();

  final TextEditingController nameController;
  final TextEditingController urlController;
  final TextEditingController priceController;
  final TextEditingController updaterController;
  final TextEditingController timeController;

  void dispose() {
    nameController.dispose();
    urlController.dispose();
    priceController.dispose();
    updaterController.dispose();
    timeController.dispose();
  }
}

class _SourceTable extends StatelessWidget {
  const _SourceTable({required this.rows, required this.onDelete});

  final List<_SourceRow> rows;
  final ValueChanged<_SourceRow> onDelete;

  @override
  Widget build(BuildContext context) {
    const widths = [100.0, 200.0, 80.0, 100.0, 120.0, 40.0];
    const labels = ['来源名称', '来源URL', '采购价 ￥', '最后更新人', '最后更新时间', ''];
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.gray200),
        borderRadius: BorderRadius.circular(5),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: widths.reduce((a, b) => a + b),
          child: Column(
            children: [
              Container(
                color: AppColors.gray50,
                child: Row(
                  children: [
                    for (var i = 0; i < widths.length; i++)
                      SizedBox(
                        width: widths[i],
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          child: Text(
                            context.localizeFallback(labels[i]),
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              for (final row in rows)
                Container(
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: AppColors.softBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      _SourceCell(
                        width: widths[0],
                        controller: row.nameController,
                        hint: '例: 1688',
                      ),
                      _SourceCell(
                        width: widths[1],
                        controller: row.urlController,
                        hint: 'https://detail.1688.com/offer/...',
                      ),
                      _SourceCell(
                        width: widths[2],
                        controller: row.priceController,
                      ),
                      _SourceCell(
                        width: widths[3],
                        controller: row.updaterController,
                        hint: '更新人',
                      ),
                      _SourceCell(
                        width: widths[4],
                        controller: row.timeController,
                      ),
                      SizedBox(
                        width: widths[5],
                        child: IconButton(
                          onPressed: () => onDelete(row),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 15,
                          ),
                          color: AppColors.textFaint,
                          tooltip: context.tr('ui.delete_source', '删除来源'),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceCell extends StatelessWidget {
  const _SourceCell({required this.width, required this.controller, this.hint});

  final double width;
  final TextEditingController controller;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
        child: TextField(
          controller: controller,
          style: const TextStyle(fontSize: 11),
          decoration: InputDecoration(
            hintText: hint == null ? null : context.localizeFallback(hint!),
            hintStyle: const TextStyle(
              color: AppColors.textFaint,
              fontSize: 10.5,
            ),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 5,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(4),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(4),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(4),
              borderSide: const BorderSide(color: AppColors.purple),
            ),
          ),
        ),
      ),
    );
  }
}

class _PriceTierRow {
  _PriceTierRow()
    : thresholdController = TextEditingController(),
      priceController = TextEditingController();

  final TextEditingController thresholdController;
  final TextEditingController priceController;

  void dispose() {
    thresholdController.dispose();
    priceController.dispose();
  }
}

class _PriceTierEditor extends StatelessWidget {
  const _PriceTierEditor({required this.row, required this.onDelete});

  final _PriceTierRow row;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          context.tr('ui.quantity', '采购量 ≥'),
          style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 82,
          child: AppTextField(
            controller: row.thresholdController,
            small: true,
            hint: '0',
            keyboardType: TextInputType.number,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          context.tr('ui.unit_price', '单价 ¥'),
          style: const TextStyle(color: AppColors.textMuted, fontSize: 11),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 100,
          child: AppTextField(
            controller: row.priceController,
            small: true,
            hint: '0',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          onPressed: onDelete,
          icon: const Icon(Icons.close_rounded, size: 14),
          color: AppColors.textFaint,
          tooltip: context.tr('ui.delete_price_tier', '删除阶梯'),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}
