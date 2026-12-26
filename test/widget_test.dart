import 'package:daily_hub/app/daily_hub_app.dart';
import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/features/body/state/habits_controller.dart';
import 'package:daily_hub/features/body/state/meals_controller.dart';
import 'package:daily_hub/features/body/state/weight_controller.dart';
import 'package:daily_hub/features/items/data/tracked_item.dart';
import 'package:daily_hub/features/items/state/items_controller.dart';
import 'package:daily_hub/features/items/widgets/expiry_banner.dart';
import 'package:daily_hub/features/settings/state/settings_controller.dart';
import 'package:daily_hub/features/settings/state/sync_controller.dart';
import 'package:daily_hub/features/tools/data/opened_document.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  setUp(() {
    LocalStore.initInMemoryForTest();
  });

  tearDown(() async {
    await LocalStore.close();
  });

  testWidgets('DailyHubApp navigates all 4 tabs, jumps via ExpiryBanner, and switches dark theme', (tester) async {
    final settings = SettingsController();
    final items = ItemsController();
    await items.add(
      name: '降噪耳机',
      category: ItemCategory.electronics,
      expiryDate: DateTime.now().add(const Duration(days: 7)),
      remindDaysBefore: 30,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider(create: (_) => WeightController()),
          ChangeNotifierProvider(create: (_) => MealsController()),
          ChangeNotifierProvider(create: (_) => HabitsController()),
          ChangeNotifierProvider.value(value: items),
          ChangeNotifierProvider(create: (_) => SyncController()),
        ],
        child: const DailyHubApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Starts on Body tab with ExpiryBanner visible
    expect(find.text('身体与习惯'), findsOneWidget);
    expect(find.byType(ExpiryBanner), findsOneWidget);

    // Tapping ExpiryBanner jumps directly to real ItemsPage
    await tester.tap(find.byType(ExpiryBanner));
    await tester.pumpAndSettle();
    expect(find.text('物品与提醒'), findsOneWidget);
    expect(find.text('降噪耳机'), findsOneWidget);

    // Switch to real ToolsPage tab
    await tester.tap(find.text('工具'));
    await tester.pumpAndSettle();
    expect(find.text('打开 Markdown 文件'), findsOneWidget);
    expect(find.text('打开 PDF 文件'), findsOneWidget);

    // Switch to Settings tab and select dark theme
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('外观与主题'), findsOneWidget);
    expect(find.text('S3 云端同步'), findsOneWidget);
    expect(find.text('去配置'), findsOneWidget);

    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(settings.themeMode, ThemeMode.dark);
  });

  testWidgets('DailyHubApp opens initialDocument and preserves HomeShell on back', (tester) async {
    const initialDoc = OpenedDocument(
      name: 'launch.md',
      kind: DocumentKind.markdown,
      markdownText: '# 外部打开测试',
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsController()),
          ChangeNotifierProvider(create: (_) => WeightController()),
          ChangeNotifierProvider(create: (_) => MealsController()),
          ChangeNotifierProvider(create: (_) => HabitsController()),
          ChangeNotifierProvider(create: (_) => ItemsController()),
          ChangeNotifierProvider(create: (_) => SyncController()),
        ],
        child: const DailyHubApp(initialDocument: initialDoc),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('launch.md'), findsOneWidget);
    expect(find.text('外部打开测试'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('身体与习惯'), findsOneWidget);
  });
}
