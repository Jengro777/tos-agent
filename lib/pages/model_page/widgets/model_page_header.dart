part of '../model_page.dart';

class _ModelPageHeader extends StatelessWidget {
  const _ModelPageHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.gray200)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Row(
        children: [
          const Icon(
            Icons.tune_rounded,
            size: 18,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 9),
          Text(
            context.tr('model.settings', '模型设置'),
            style: const TextStyle(
              color: AppColors.textStrong,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          const _HeaderEnvironment(),
        ],
      ),
    );
  }
}

class _HeaderEnvironment extends StatelessWidget {
  const _HeaderEnvironment();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: const BoxDecoration(
            color: AppColors.green,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 7),
        const Text(
          '直连 / AI Gateway',
          style: TextStyle(color: AppColors.textMuted, fontSize: 11),
        ),
      ],
    );
  }
}

class _CompatibilityNotice extends StatelessWidget {
  const _CompatibilityNotice({required this.onOpenDocs});

  final VoidCallback onOpenDocs;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gray200),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              color: AppColors.blue50,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.info_outline_rounded,
              size: 17,
              color: AppColors.blue,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              context.tr(
                'model.system_credentials_notice',
                '系统凭据只在服务端管理，可按服务商选择官方直连或 Cloudflare AI Gateway BYOK；密钥不会下发到浏览器。',
              ),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onOpenDocs,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textStrong,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(context.tr('ui.view_docs', '查看文档')),
                const SizedBox(width: 3),
                const Icon(Icons.north_east_rounded, size: 13),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
