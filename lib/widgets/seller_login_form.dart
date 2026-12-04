import 'dart:async';
import 'dart:math' as math;

import 'package:country_search/country_search.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/seller_account.dart';
import '../l10n/app_localizations.dart';
import '../services/merchant/seller_auth_service.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

enum _SellerLoginMode { password, email, mobile }

class SellerLoginForm extends StatefulWidget {
  const SellerLoginForm({
    super.key,
    required this.authService,
    required this.onLoggedIn,
    required this.keyPrefix,
    required this.passwordSubmitLabel,
    required this.idleMessage,
    this.autofocus = true,
  });

  final SellerAuthService authService;
  final ValueChanged<SellerSession> onLoggedIn;
  final String keyPrefix;
  final String passwordSubmitLabel;
  final String idleMessage;
  final bool autofocus;

  @override
  State<SellerLoginForm> createState() => _SellerLoginFormState();
}

class _SellerLoginFormState extends State<SellerLoginForm> {
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;
  late final TextEditingController _emailController;
  late final TextEditingController _emailCodeController;
  late final TextEditingController _phoneController;
  late final TextEditingController _phoneCodeController;
  late Country _selectedCountry;

  _SellerLoginMode _mode = _SellerLoginMode.password;
  bool _loggingIn = false;
  bool _sendingCode = false;
  bool _obscurePassword = true;
  int _cooldown = 0;
  Timer? _cooldownTimer;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    final environment = widget.authService.environment;
    _usernameController = TextEditingController(
      text: environment.defaultUsername,
    );
    _passwordController = TextEditingController(
      text: environment.defaultPassword,
    );
    _emailController = TextEditingController();
    _emailCodeController = TextEditingController();
    _selectedCountry = CountryData.countries.firstWhere(
      (country) => country.code == environment.defaultCountryCode,
      orElse: () => Country(
        code: environment.defaultCountryCode,
        flag: '',
        phoneCode: environment.defaultPhonePrefix,
      ),
    );
    _phoneController = TextEditingController();
    _phoneCodeController = TextEditingController();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _usernameController.dispose();
    _passwordController.dispose();
    _emailController.dispose();
    _emailCodeController.dispose();
    _phoneController.dispose();
    _phoneCodeController.dispose();
    super.dispose();
  }

  String _key(String suffix) => '${widget.keyPrefix}-$suffix';

  void _changeMode(_SellerLoginMode mode) {
    if (_mode == mode || _loggingIn || _sendingCode) return;
    setState(() {
      _mode = mode;
      _error = null;
      _notice = null;
    });
  }

  Future<void> _submit() async {
    if (_loggingIn || _sendingCode) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loggingIn = true;
      _error = null;
      _notice = null;
    });

    try {
      final session = switch (_mode) {
        _SellerLoginMode.password => await widget.authService.login(
          _usernameController.text,
          _passwordController.text,
        ),
        _SellerLoginMode.email => await widget.authService.loginWithCode(
          type: SellerCodeLoginType.email,
          identifier: _emailController.text,
          code: _emailCodeController.text,
        ),
        _SellerLoginMode.mobile => await widget.authService.loginWithCode(
          type: SellerCodeLoginType.mobile,
          identifier:
              '${_selectedCountry.phoneCode}'
              '${_phoneController.text.replaceAll(RegExp(r'[\s-]+'), '').trim()}',
          code: _phoneCodeController.text,
        ),
      };
      if (!mounted) return;
      setState(() => _loggingIn = false);
      TextInput.finishAutofillContext();
      widget.onLoggedIn(session);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loggingIn = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _sendCode() async {
    if (_loggingIn || _sendingCode || _cooldown > 0) return;
    setState(() {
      _sendingCode = true;
      _error = null;
      _notice = null;
    });

    try {
      final code = _mode == _SellerLoginMode.email
          ? await widget.authService.sendEmailCode(_emailController.text)
          : await widget.authService.sendPhoneCode(
              phonePrefix: _selectedCountry.phoneCode,
              phone: _phoneController.text,
            );
      if (!mounted) return;

      final codeController = _mode == _SellerLoginMode.email
          ? _emailCodeController
          : _phoneCodeController;
      final autoFilled = code != null && RegExp(r'^[0-9]{6}$').hasMatch(code);
      if (autoFilled) codeController.text = code;
      setState(() {
        _sendingCode = false;
        _notice = autoFilled
            ? '验证码已发送，测试验证码已自动填入'
            : '验证码已发送，请查收${_mode == _SellerLoginMode.email ? '邮箱' : '短信'}';
      });
      _startCooldown();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _sendingCode = false;
        _error = error.toString();
      });
    }
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldown = 60);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldown <= 1) {
        timer.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown -= 1);
      }
    });
  }

  Future<void> _chooseCountry() async {
    final selected = await showDialog<Country>(
      context: context,
      builder: (context) => _CountrySelectionDialog(
        keyPrefix: widget.keyPrefix,
        selectedCountry: _selectedCountry,
      ),
    );
    if (!mounted || selected == null) return;
    setState(() {
      _selectedCountry = selected;
      _error = null;
      _notice = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AutofillGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _LoginModeTabs(
            mode: _mode,
            enabled: !_loggingIn && !_sendingCode,
            onChanged: _changeMode,
            keyFor: (mode) => _key('mode-${mode.name}'),
          ),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            layoutBuilder: (currentChild, previousChildren) {
              return Stack(
                alignment: Alignment.topCenter,
                children: [...previousChildren, ?currentChild],
              );
            },
            child: switch (_mode) {
              _SellerLoginMode.password => _buildPasswordFields(),
              _SellerLoginMode.email => _buildEmailFields(),
              _SellerLoginMode.mobile => _buildMobileFields(),
            },
          ),
          const SizedBox(height: 14),
          _buildStatus(),
          const SizedBox(height: 16),
          SizedBox(
            height: 44,
            child: AppButton(
              key: Key(_key('submit')),
              label: _loggingIn ? '正在登录...' : widget.passwordSubmitLabel,
              icon: _loggingIn ? null : Icons.arrow_forward_rounded,
              onPressed: _loggingIn ? null : _submit,
              variant: AppButtonVariant.primary,
              expand: true,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordFields() {
    return Column(
      key: const ValueKey('password'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('店铺账号'),
        AppTextField(
          key: Key(_key('username')),
          controller: _usernameController,
          hint: '请输入店铺账号',
          autofocus: widget.autofocus,
          enabled: !_loggingIn,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 14),
        const FieldLabel('密码'),
        TextField(
          key: Key(_key('password')),
          controller: _passwordController,
          obscureText: _obscurePassword,
          enabled: !_loggingIn,
          autofillHints: const [AutofillHints.password],
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          cursorColor: AppColors.purple,
          style: const TextStyle(
            fontSize: 14,
            height: 1.45,
            color: AppColors.textStrong,
          ),
          decoration: InputDecoration(
            hintText: context.tr('ui.enter_password', '请输入密码'),
            hintStyle: const TextStyle(
              fontSize: 14,
              color: AppColors.textFaint,
              fontWeight: FontWeight.w400,
            ),
            suffixIcon: IconButton(
              tooltip: _obscurePassword
                  ? context.tr('ui.show_password', '显示密码')
                  : context.tr('ui.hide_password', '隐藏密码'),
              onPressed: _loggingIn
                  ? null
                  : () => setState(() => _obscurePassword = !_obscurePassword),
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 18,
                color: AppColors.textFaint,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmailFields() {
    return Column(
      key: const ValueKey('email'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('邮箱'),
        AppTextField(
          key: Key(_key('email')),
          controller: _emailController,
          hint: '请输入登录邮箱',
          keyboardType: TextInputType.emailAddress,
          autofocus: widget.autofocus,
          enabled: !_loggingIn,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 14),
        const FieldLabel('邮箱验证码'),
        _buildCodeField(
          controller: _emailCodeController,
          fieldKey: _key('email-code'),
          sendKey: _key('send-email-code'),
          hint: '请输入 6 位验证码',
        ),
      ],
    );
  }

  Widget _buildMobileFields() {
    return Column(
      key: const ValueKey('mobile'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('手机号'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 112,
              child: _CountryCodeSelector(
                key: Key(_key('phone-prefix')),
                country: _selectedCountry,
                enabled: !_loggingIn,
                onTap: _chooseCountry,
                valueKey: Key(_key('phone-prefix-value')),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: AppTextField(
                key: Key(_key('phone')),
                controller: _phoneController,
                hint: '请输入手机号',
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9 -]')),
                  LengthLimitingTextInputFormatter(20),
                ],
                autofocus: widget.autofocus,
                enabled: !_loggingIn,
                textInputAction: TextInputAction.next,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const FieldLabel('手机验证码'),
        _buildCodeField(
          controller: _phoneCodeController,
          fieldKey: _key('phone-code'),
          sendKey: _key('send-phone-code'),
          hint: '请输入 6 位验证码',
        ),
      ],
    );
  }

  Widget _buildCodeField({
    required TextEditingController controller,
    required String fieldKey,
    required String sendKey,
    required String hint,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: AppTextField(
            key: Key(fieldKey),
            controller: controller,
            hint: hint,
            height: 40,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            enabled: !_loggingIn,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 108,
          height: 40,
          child: AppButton(
            key: Key(sendKey),
            label: _sendingCode
                ? context.tr('ui.sending', '发送中...')
                : _cooldown > 0
                ? context.localizeFallback('${_cooldown}s')
                : context.tr('ui.get_code', '获取验证码'),
            onPressed: _loggingIn || _sendingCode || _cooldown > 0
                ? null
                : _sendCode,
            variant: AppButtonVariant.outline,
            small: true,
            expand: true,
          ),
        ),
      ],
    );
  }

  Widget _buildStatus() {
    final hasError = _error != null;
    final hasNotice = _notice != null;
    final foreground = hasError
        ? AppColors.red
        : hasNotice
        ? AppColors.green600
        : AppColors.textMuted;
    return AnimatedContainer(
      key: Key(_key('status')),
      duration: const Duration(milliseconds: 160),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: hasError
            ? const Color(0xFFFEF2F2)
            : hasNotice
            ? AppColors.green50
            : AppColors.gray50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: hasError
              ? const Color(0xFFFECACA)
              : hasNotice
              ? const Color(0xFFBBF7D0)
              : AppColors.gray100,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            _loggingIn || _sendingCode
                ? Icons.sync_rounded
                : hasError
                ? Icons.error_outline_rounded
                : hasNotice
                ? Icons.mark_email_read_outlined
                : Icons.shield_outlined,
            size: 14,
            color: hasError ? AppColors.red : foreground,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              _loggingIn
                  ? context.tr('ui.verifying_store_account', '正在验证店铺账号，请稍候...')
                  : _sendingCode
                  ? context.tr('ui.sending_code_wait', '正在发送验证码，请稍候...')
                  : context.localizeFallback(
                      _error ?? _notice ?? widget.idleMessage,
                    ),
              style: TextStyle(color: foreground, fontSize: 10, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginModeTabs extends StatelessWidget {
  const _LoginModeTabs({
    required this.mode,
    required this.enabled,
    required this.onChanged,
    required this.keyFor,
  });

  final _SellerLoginMode mode;
  final bool enabled;
  final ValueChanged<_SellerLoginMode> onChanged;
  final String Function(_SellerLoginMode mode) keyFor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.gray50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gray100),
      ),
      child: Row(
        children: [
          for (final item in _SellerLoginMode.values)
            Expanded(
              child: InkWell(
                key: Key(keyFor(item)),
                onTap: enabled ? () => onChanged(item) : null,
                borderRadius: BorderRadius.circular(7),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: mode == item ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                    boxShadow: mode == item
                        ? const [
                            BoxShadow(
                              color: Color(0x120F172A),
                              blurRadius: 5,
                              offset: Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    context.localizeFallback(switch (item) {
                      _SellerLoginMode.password => '账号密码',
                      _SellerLoginMode.email => '邮箱验证码',
                      _SellerLoginMode.mobile => '手机验证码',
                    }),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: mode == item
                          ? AppColors.purple700
                          : AppColors.textMuted,
                      fontSize: 11,
                      fontWeight: mode == item
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CountryCodeSelector extends StatelessWidget {
  const _CountryCodeSelector({
    super.key,
    required this.country,
    required this.enabled,
    required this.onTap,
    required this.valueKey,
  });

  final Country country;
  final bool enabled;
  final VoidCallback onTap;
  final Key valueKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: context.l10n.isEnglish
          ? 'Select country code. Current code: ${country.phoneCode}'
          : '选择国家区号，当前为 ${country.phoneCode}',
      child: Material(
        color: enabled ? Colors.white : AppColors.gray50,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Text(
                  country.flag.isEmpty ? country.code : country.flag,
                  style: const TextStyle(fontSize: 15),
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    country.phoneCode,
                    key: valueKey,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: enabled
                          ? AppColors.textStrong
                          : AppColors.textFaint,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: AppColors.textFaint,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CountrySelectionDialog extends StatefulWidget {
  const _CountrySelectionDialog({
    required this.keyPrefix,
    required this.selectedCountry,
  });

  final String keyPrefix;
  final Country selectedCountry;

  @override
  State<_CountrySelectionDialog> createState() =>
      _CountrySelectionDialogState();
}

class _CountrySelectionDialogState extends State<_CountrySelectionDialog> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final countryLocalizations = CountryLocalizations.of(context);
    final localizedNames = countryLocalizations.allCountryNames;
    final englishNames = CountryLocalizationsEn().allCountryNames;
    final query = _query.trim().toLowerCase();
    final normalizedPhoneQuery = query.replaceAll(RegExp(r'[\s()+-]+'), '');
    final countries =
        CountryData.countries.where((country) {
          if (query.isEmpty) return true;
          final localizedName = (localizedNames[country.code] ?? country.code)
              .toLowerCase();
          final englishName = (englishNames[country.code] ?? country.code)
              .toLowerCase();
          final phoneCode = country.phoneCode.replaceAll('+', '');
          return localizedName.contains(query) ||
              englishName.contains(query) ||
              country.code.toLowerCase().contains(query) ||
              (normalizedPhoneQuery.isNotEmpty &&
                  phoneCode.contains(normalizedPhoneQuery));
        }).toList()..sort((a, b) {
          final aName = localizedNames[a.code] ?? a.code;
          final bName = localizedNames[b.code] ?? b.code;
          return aName.compareTo(bName);
        });
    final dialogHeight = math.min(
      560.0,
      MediaQuery.sizeOf(context).height - 48,
    );

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SizedBox(
        width: 440,
        height: dialogHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr('ui.select_country_region', '选择国家/地区'),
                      style: const TextStyle(
                        color: AppColors.textStrong,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    key: Key('${widget.keyPrefix}-country-close'),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: context.tr('common.close', '关闭'),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: TextField(
                key: Key('${widget.keyPrefix}-country-search'),
                controller: _searchController,
                autofocus: true,
                onChanged: (value) => setState(() => _query = value),
                cursorColor: AppColors.purple,
                style: const TextStyle(
                  color: AppColors.textStrong,
                  fontSize: 13,
                ),
                decoration: InputDecoration(
                  hintText: context.tr(
                    'ui.search_country_code_dialing',
                    '搜索国家、代码或区号',
                  ),
                  hintStyle: const TextStyle(
                    color: AppColors.textFaint,
                    fontSize: 12,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: AppColors.textFaint,
                  ),
                  filled: true,
                  fillColor: AppColors.gray50,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 11),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: const BorderSide(color: AppColors.purple),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: AppColors.gray100),
            Expanded(
              child: countries.isEmpty
                  ? Center(
                      child: Text(
                        context.tr(
                          'ui.no_matching_country_region',
                          '未找到匹配的国家或地区',
                        ),
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: countries.length,
                      separatorBuilder: (_, _) => const Divider(
                        height: 1,
                        indent: 52,
                        color: AppColors.gray100,
                      ),
                      itemBuilder: (context, index) {
                        final country = countries[index];
                        final selected =
                            country.code == widget.selectedCountry.code;
                        final localizedName =
                            localizedNames[country.code] ?? country.code;
                        final englishName =
                            englishNames[country.code] ?? country.code;
                        return InkWell(
                          key: Key(
                            '${widget.keyPrefix}-country-option-${country.code}',
                          ),
                          onTap: () => Navigator.of(context).pop(country),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 9,
                            ),
                            color: selected
                                ? AppColors.purple50.withValues(alpha: 0.55)
                                : Colors.transparent,
                            child: Row(
                              children: [
                                Text(
                                  country.flag,
                                  style: const TextStyle(fontSize: 19),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        localizedName,
                                        style: const TextStyle(
                                          color: AppColors.textStrong,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$englishName · ${country.code}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppColors.textFaint,
                                          fontSize: 9,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  country.phoneCode,
                                  style: TextStyle(
                                    color: selected
                                        ? AppColors.purple700
                                        : AppColors.textSecondary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (selected) ...[
                                  const SizedBox(width: 7),
                                  const Icon(
                                    Icons.check_rounded,
                                    size: 15,
                                    color: AppColors.purple600,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
