import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'l10n/app_localizations.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final locale = WidgetsBinding.instance.platformDispatcher.locale;
  runApp(
    AiProductPublisherApp(
      initialLanguage: locale.languageCode == 'en'
          ? AppLanguage.english
          : AppLanguage.chinese,
    ),
  );
}
