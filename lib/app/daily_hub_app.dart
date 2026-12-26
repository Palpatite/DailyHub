import 'dart:async';

import 'package:daily_hub/app/home_shell.dart';
import 'package:daily_hub/app/theme/app_theme.dart';
import 'package:daily_hub/features/settings/state/settings_controller.dart';
import 'package:daily_hub/features/tools/data/opened_document.dart';
import 'package:daily_hub/features/tools/pages/tools_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class DailyHubApp extends StatefulWidget {
  const DailyHubApp({
    super.key,
    this.initialDocument,
    this.externalDocuments,
  });

  final OpenedDocument? initialDocument;
  final Stream<OpenedDocument>? externalDocuments;

  @override
  State<DailyHubApp> createState() => _DailyHubAppState();
}

class _DailyHubAppState extends State<DailyHubApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<OpenedDocument>? _docSub;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialDocument;
    if (initial != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openDoc(initial));
    }
    _docSub = widget.externalDocuments?.listen(_openDoc);
  }

  void _openDoc(OpenedDocument doc) {
    final nav = _navigatorKey.currentState;
    if (nav == null) return;
    openDocumentViewer(nav, doc);
  }

  @override
  void dispose() {
    _docSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    return MaterialApp(
      title: 'DailyHub',
      navigatorKey: _navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(settings.accentColor),
      darkTheme: AppTheme.dark(settings.accentColor),
      themeMode: settings.themeMode,
      home: const HomeShell(),
    );
  }
}
