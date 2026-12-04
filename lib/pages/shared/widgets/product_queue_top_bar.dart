part of '../product_queue_page.dart';

class _QueueTopBar extends StatelessWidget {
  const _QueueTopBar({required this.config});

  final ProductQueueConfig config;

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
          Icon(config.icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 9),
          Text(
            config.title,
            style: const TextStyle(
              color: AppColors.textStrong,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          const _QueueEnvironment(),
        ],
      ),
    );
  }
}

class _QueueEnvironment extends StatelessWidget {
  const _QueueEnvironment();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.sync_rounded, size: 14, color: AppColors.textFaint),
        SizedBox(width: 6),
        Text(
          '数据已同步',
          style: TextStyle(color: AppColors.textMuted, fontSize: 11),
        ),
      ],
    );
  }
}
