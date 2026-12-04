import '../shared/product_queue_page.dart';

class DraftBoxPage extends ProductQueuePage {
  const DraftBoxPage({
    super.key,
    required super.loadItems,
    required super.refreshRevision,
    super.onEditDraft,
    super.onCreateDraft,
  }) : super(kind: ProductQueueKind.draft);
}
