import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_theme.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/body/state/meals_controller.dart';
import 'package:streak/features/body/state/weight_controller.dart';
import 'package:streak/features/desk_island/desk_island_host.dart';
import 'package:streak/features/focus/state/focus_controller.dart';
import 'package:streak/features/habits/state/habits_controller.dart';
import 'package:streak/features/items/state/items_controller.dart';
import 'package:streak/features/room/widgets/room_entry.dart';
import 'package:streak/features/settings/pages/minimal_settings_page.dart';
import 'package:streak/features/settings/pages/settings_page.dart';
import 'package:streak/features/settings/state/settings_controller.dart';
import 'package:streak/features/statistics/pages/minimal_statistics_page.dart';
import 'package:streak/features/statistics/pages/statistics_page.dart';
import 'package:streak/features/sync/state/sync_controller.dart';
import 'package:streak/l10n/app_localizations.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    await initializeDateFormatting();
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('dailyhub_v2_t2_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDown(() async {
    await Hive.close().timeout(
      const Duration(seconds: 2),
      onTimeout: () => const <void>[],
    );
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } on FileSystemException {
      return;
    }
  });

  test('Express style falls back to Classic, Notes & DeskIsland are forced off', () async {
    await LocalStore.writeSetting('appStyle', 2);
    await LocalStore.writeSetting('notesEnabled', true);
    final settings = SettingsController();
    expect(settings.appStyle, 0);
    expect(settings.isExpressStyle, isFalse);
    expect(settings.notesEnabled, isFalse);
    expect(DeskIslandHost.supported, isFalse);
  });

  testWidgets('StatisticsPage does not render RoomEntry', (tester) async {
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsController()),
        ChangeNotifierProvider(create: (_) => HabitsController()),
        ChangeNotifierProvider(create: (_) => FocusController()),
        ChangeNotifierProvider(create: (_) => WeightController(persist: false)),
        ChangeNotifierProvider(create: (_) => MealsController(persist: false)),
        ChangeNotifierProvider(
          create: (_) => ItemsController(
            persist: false,
            onSchedule: (_) async {},
            onCancel: (_) async {},
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light(const Color(0xFF7C3AED), 0),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const StatisticsPage(),
      ),
    ));
    await tester.pump();
    expect(find.byType(RoomEntry), findsNothing);
  });

  testWidgets('ClassicSettingsPage omits Support card', (tester) async {
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsController()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(const Color(0xFF7C3AED), 0),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const ClassicSettingsPage(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Support'), findsNothing);
  });

  testWidgets('MinimalSettingsPage omits Support card', (tester) async {
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsController()),
        ChangeNotifierProvider(create: (_) => SyncController(persist: false)),
      ],
      child: MaterialApp(
        theme: AppTheme.light(const Color(0xFF7C3AED), 0),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const MinimalSettingsPage(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Support'), findsNothing);
    expect(find.text('DAILYHUB'), findsOneWidget);
  });

  testWidgets('MinimalStatisticsPage omits RoomEntry', (tester) async {
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsController()),
        ChangeNotifierProvider(create: (_) => HabitsController()),
        ChangeNotifierProvider(create: (_) => FocusController()),
      ],
      child: MaterialApp(
        theme: AppTheme.light(const Color(0xFF7C3AED), 0),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const MinimalStatisticsPage(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(RoomEntry), findsNothing);
  });
}
