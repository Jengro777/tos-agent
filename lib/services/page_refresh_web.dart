import 'package:web/web.dart' as web;

Future<void> refreshCurrentPage() {
  web.window.location.reload();
  return Future<void>.value();
}
