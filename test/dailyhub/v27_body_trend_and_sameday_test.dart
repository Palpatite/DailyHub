import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:streak/app/theme/app_theme.dart';
import 'package:streak/core/database/local_store.dart';
import 'package:streak/features/body/data/body_fat_entry.dart';
import 'package:streak/features/body/data/weight_entry.dart';
import 'package:streak/features/body/state/body_fat_controller.dart';
import 'package:streak/features/body/state/weight_controller.dart';
import 'package:streak/features/body/widgets/weight_sheet.dart';
import 'package:streak/features/settings/state/settings_controller.dart';
import 'package:streak/features/statistics/widgets/body_combined_stats_view.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('dailyhub_v27_test_');
    await LocalStore.initForTest(tempDir.path);
  });

  tearDownAll(() async {
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('BodyTrendSummary.compute verdicts', () {
    List<WeightEntry> ws(double w1, double w2) => [
          WeightEntry(
            id: 'w1',
            recordedAt: DateTime(2026, 6, 1),
            weightKg: w1,
            updatedAt: DateTime(2026, 6, 1),
          ),
          WeightEntry(
            id: 'w2',
            recordedAt: DateTime(2026, 7, 1),
            weightKg: w2,
            updatedAt: DateTime(2026, 7, 1),
          ),
        ];

    List<BodyFatEntry> bfs(double b1, double b2) => [
          BodyFatEntry(
            id: 'b1',
            recordedAt: DateTime(2026, 6, 1),
            bodyFatPercent: b1,
            updatedAt: DateTime(2026, 6, 1),
          ),
          BodyFatEntry(
            id: 'b2',
            recordedAt: DateTime(2026, 7, 1),
            bodyFatPercent: b2,
            updatedAt: DateTime(2026, 7, 1),
          ),
        ];

    test('detects muscleGain when weight rises and body fat drops', () {
      final s = BodyTrendSummary.compute(ws(70.0, 71.5), bfs(20.0, 18.5));
      expect(s.verdict, BodyTrendVerdict.muscleGain);
      expect(s.deltaWeightKg, closeTo(1.5, 0.01));
      expect(s.deltaBodyFatPct, closeTo(-1.5, 0.01));
      expect(s.deltaLeanMassKg!, greaterThan(2.0));
      expect(s.deltaFatMassKg!, lessThan(0.0));
    });

    test('detects fatLoss, recomp, muscleLossRisk, fatGain, and steady', () {
      expect(
        BodyTrendSummary.compute(ws(72.0, 70.0), bfs(22.0, 20.0)).verdict,
        BodyTrendVerdict.fatLoss,
      );
      expect(
        BodyTrendSummary.compute(ws(70.0, 70.1), bfs(20.0, 18.5)).verdict,
        BodyTrendVerdict.recomp,
      );
      expect(
        BodyTrendSummary.compute(ws(72.0, 70.0), bfs(18.0, 19.5)).verdict,
        BodyTrendVerdict.muscleLossRisk,
      );
      expect(
        BodyTrendSummary.compute(ws(70.0, 72.0), bfs(18.0, 20.0)).verdict,
        BodyTrendVerdict.fatGain,
      );
      expect(
        BodyTrendSummary.compute(ws(70.0, 70.1), bfs(18.0, 18.1)).verdict,
        BodyTrendVerdict.steady,
      );
    });
  });

  group('Same-day lookup & WeightSheet overwrite', () {
    testWidgets('detects same-day entry and overwrites by default', (tester) async {
      final today = DateTime.now();
      final weightCtrl = WeightController(
        persist: false,
        initialEntries: [
          WeightEntry(
            id: 'w1',
            recordedAt: today,
            weightKg: 70.2,
            updatedAt: today,
          ),
        ],
      );
      final bfCtrl = BodyFatController(
        persist: false,
        initialEntries: [
          BodyFatEntry(
            id: 'b1',
            recordedAt: today,
            bodyFatPercent: 19.0,
            updatedAt: today,
          ),
        ],
      );

      expect(weightCtrl.latestOnDay(today)?.id, 'w1');
      expect(bfCtrl.latestOnDay(today)?.id, 'b1');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsController()),
            ChangeNotifierProvider.value(value: weightCtrl),
            ChangeNotifierProvider.value(value: bfCtrl),
          ],
          child: MaterialApp(
            theme: AppTheme.light(const Color(0xFF7C3AED), 0),
            home: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => showWeightSheet(context),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Same-day banner visible with default 覆盖更新
      expect(find.textContaining('该日已有记录'), findsOneWidget);
      expect(find.text('覆盖更新'), findsOneWidget);
      expect(find.text('追加新条'), findsOneWidget);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '69.8');
      await tester.enterText(fields.at(1), '18.2');
      await tester.tap(find.text('更新记录'));
      await tester.pumpAndSettle();

      // Still 1 weight and 1 body fat entry (overwritten, not duplicated)
      expect(weightCtrl.entries.length, 1);
      expect(weightCtrl.entries.first.weightKg, closeTo(69.8, 0.01));
      expect(bfCtrl.entries.length, 1);
      expect(bfCtrl.entries.first.bodyFatPercent, closeTo(18.2, 0.01));
    });
  });

  group('BodyCombinedStatsView v2.7 UI', () {
    testWidgets('renders diagnosis card and lean vs fat delta chart', (tester) async {
      final now = DateTime.now();
      final d1 = now.subtract(const Duration(days: 20));
      final d2 = now.subtract(const Duration(days: 2));
      final weightCtrl = WeightController(
        persist: false,
        initialEntries: [
          WeightEntry(id: 'w1', recordedAt: d1, weightKg: 70.0, updatedAt: d1),
          WeightEntry(id: 'w2', recordedAt: d2, weightKg: 71.2, updatedAt: d2),
        ],
      );
      final bfCtrl = BodyFatController(
        persist: false,
        initialEntries: [
          BodyFatEntry(id: 'b1', recordedAt: d1, bodyFatPercent: 20.0, updatedAt: d1),
          BodyFatEntry(id: 'b2', recordedAt: d2, bodyFatPercent: 18.5, updatedAt: d2),
        ],
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsController()),
            ChangeNotifierProvider.value(value: weightCtrl),
            ChangeNotifierProvider.value(value: bfCtrl),
          ],
          child: MaterialApp(
            theme: AppTheme.light(const Color(0xFF7C3AED), 0),
            home: Scaffold(
              body: SingleChildScrollView(
                child: BodyCombinedStatsView(year: now.year),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('增肌塑形'), findsOneWidget);
      expect(find.text('体重 × 体脂率双轴对比'), findsOneWidget);
      expect(find.text('瘦体重 vs 脂肪重变化 (Δkg)'), findsOneWidget);
    });
  });
}
