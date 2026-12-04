import '../shared/product_queue_page.dart';

class PendingReviewPage extends ProductQueuePage {
  const PendingReviewPage({
    super.key,
    required super.loadItems,
    required super.refreshRevision,
    super.loadReviewDetail,
  }) : super(kind: ProductQueueKind.review);
}
