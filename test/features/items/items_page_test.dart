import 'package:daily_hub/app/theme/app_palette.dart';
import 'package:daily_hub/app/theme/app_theme.dart';
import 'package:daily_hub/core/database/local_store.dart';
import 'package:daily_hub/features/items/data/tracked_item.dart';
import 'package:daily_hub/features/items/pages/items_page.dart';
import 'package:daily_hub/features/items/state/items_controller.dart';
import 'package:daily_hub/features/items/widgets/expiry_banner.dart';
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

  testWidgets('ItemsPage filters categories and displays status badges', (tester) async {
    final controller = ItemsController();
    final now = DateTime.now();
    await controller.add(
      name: 'Sony 耳机',
      category: ItemCategory.electronics,
      expiryDate: now.add(const Duration(days: 10)),
      remindDaysBefore: 30,
    );
    await controller.add(
      name: '布洛芬',
      category: ItemCategory.medicine,
      expiryDate: now.subtract(const Duration(days: 2)),
      remindDaysBefore: 30,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp(
          theme: AppTheme.dark(AppPalette.brand),
          home: const Scaffold(body: ItemsPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sony 耳机'), findsOneWidget);
    expect(find.text('布洛芬'), findsOneWidget);
    expect(find.textContaining('已过期'), findsOneWidget);

    await tester.tap(find.text('药品临期'));
    await tester.pumpAndSettle();
    expect(find.text('布洛芬'), findsOneWidget);
    expect(find.text('Sony 耳机'), findsNothing);
  });

  testWidgets('ExpiryBanner renders when urgent items exist and triggers callback', (tester) async {
    final controller = ItemsController();
    await controller.add(
      name: '眼药水',
      category: ItemCategory.medicine,
      expiryDate: DateTime.now().add(const Duration(days: 5)),
      remindDaysBefore: 30,
    );

    var tapped = false;
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: controller,
        child: MaterialApp(
          theme: AppTheme.dark(AppPalette.brand),
          home: Scaffold(
            body: ExpiryBanner(onTap: () => tapped = true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('眼药水'), findsOneWidget);
    await tester.tap(find.byType(ExpiryBanner));
    await tester.pumpAndSettle();
    expect(tapped, isTrue);
  });
}
