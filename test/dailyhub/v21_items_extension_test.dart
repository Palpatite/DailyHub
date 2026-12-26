import 'package:flutter_test/flutter_test.dart';
import 'package:streak/features/items/data/tracked_item.dart';
import 'package:streak/features/items/state/items_controller.dart';

void main() {
  final now = DateTime(2026, 12, 26, 10, 0);

  group('ItemCategory & TrackedItem v2.1 extension', () {
    test('supports 5 categories with sensible default lead days and backward-compatible fromMap', () {
      expect(ItemCategory.values.length, 5);
      expect(ItemCategory.consumable.label, '耗材换新');
      expect(ItemCategory.subscription.label, '订阅服务');
      expect(ItemCategory.document.label, '证件到期');

      expect(ItemCategory.document.defaultRemindDays, 180);
      expect(ItemCategory.subscription.defaultRemindDays, 7);
      expect(ItemCategory.consumable.defaultRemindDays, 7);
      expect(ItemCategory.medicine.defaultRemindDays, 30);

      // Legacy map without v2.1 fields must deserialize cleanly
      final legacy = TrackedItem.fromMap({
        'id': 'old-1',
        'category': 'medicine',
        'name': '布洛芬',
        'expiryDate': '2027-06-01T00:00:00.000',
        'updatedAt': '2026-12-01T00:00:00.000',
      });
      expect(legacy.billingMode, SubscriptionBillingMode.monthly);
      expect(legacy.currency, 'CNY');
      expect(legacy.exchangeRate, 1.0);
      expect(legacy.effectivePriceCny, isNull);
    });

    test('computes CNY settlement amount from foreign currency and exchange rate', () {
      final sub = TrackedItem(
        id: 's1',
        category: ItemCategory.subscription,
        name: 'ChatGPT Plus',
        expiryDate: DateTime(2027, 1, 10),
        billingMode: SubscriptionBillingMode.monthly,
        billingIntervalMonths: 1,
        autoRenew: true,
        price: 20,
        currency: 'USD',
        exchangeRate: 7.25,
        updatedAt: now,
      );
      expect(sub.effectivePriceCny, closeTo(145.0, 0.001));
      expect(sub.monthlyEquivalentCny, closeTo(145.0, 0.001));

      final restored = TrackedItem.fromMap(sub.toMap());
      expect(restored.currency, 'USD');
      expect(restored.exchangeRate, closeTo(7.25, 0.001));
      expect(restored.autoRenew, isTrue);
      expect(restored.billingMode, SubscriptionBillingMode.monthly);
    });
  });

  group('ItemsController manual renew & subscription cost summary', () {
    test('renewItem advances consumable by cycleDays and reschedules notification', () async {
      final scheduled = <TrackedItem>[];
      final ctrl = ItemsController(
        persist: false,
        onSchedule: (item) async => scheduled.add(item),
        onCancel: (_) async {},
      );
      final brush = await ctrl.addItem(
        category: ItemCategory.consumable,
        name: '电动牙刷头',
        expiryDate: DateTime(2026, 12, 20),
        remindDaysBefore: 7,
        cycleDays: 90,
        lastRenewedDate: DateTime(2026, 9, 21),
      );
      scheduled.clear();

      final renewed = await ctrl.renewItem(brush.id, at: now);
      expect(renewed, isNotNull);
      expect(renewed!.lastRenewedDate, DateTime(2026, 12, 26));
      expect(renewed.expiryDate, DateTime(2026, 12, 26).add(const Duration(days: 90)));
      expect(scheduled.length, 1);
    });

    test('renewItem advances monthly/yearly subscription safely across month ends', () async {
      final ctrl = ItemsController(
        persist: false,
        onSchedule: (_) async {},
        onCancel: (_) async {},
      );
      final monthly = await ctrl.addItem(
        category: ItemCategory.subscription,
        name: 'iCloud+',
        expiryDate: DateTime(2027, 1, 31),
        billingMode: SubscriptionBillingMode.monthly,
        billingIntervalMonths: 1,
        price: 21,
      );
      final nextMonthly = await ctrl.renewItem(monthly.id, at: DateTime(2027, 1, 30));
      // Jan 31 + 1 month clamps safely to Feb 28 (non-leap 2027)
      expect(nextMonthly!.expiryDate, DateTime(2027, 2, 28));

      final yearly = await ctrl.addItem(
        category: ItemCategory.subscription,
        name: 'WPS 会员',
        expiryDate: DateTime(2026, 12, 28),
        billingMode: SubscriptionBillingMode.yearly,
        price: 120,
      );
      final nextYearly = await ctrl.renewItem(yearly.id, at: now);
      expect(nextYearly!.expiryDate, DateTime(2027, 12, 28));
    });

    test('subscriptionCostSummary separates recurring monthly/annual from oneTime and calculates upcoming 30d', () async {
      final ctrl = ItemsController(
        persist: false,
        onSchedule: (_) async {},
        onCancel: (_) async {},
      );
      // Monthly ¥20 (USD 10 @ 7.2 -> ¥72/mo), due in 10 days
      await ctrl.addItem(
        category: ItemCategory.subscription,
        name: 'AI 会员',
        expiryDate: DateTime(2027, 1, 5),
        billingMode: SubscriptionBillingMode.monthly,
        billingIntervalMonths: 1,
        price: 10,
        currency: 'USD',
        exchangeRate: 7.2,
      );
      // Yearly ¥120 (= ¥10/mo), due in 100 days (not in upcoming 30d)
      await ctrl.addItem(
        category: ItemCategory.subscription,
        name: '云盘年费',
        expiryDate: DateTime(2027, 4, 5),
        billingMode: SubscriptionBillingMode.yearly,
        price: 120,
        currency: 'CNY',
        exchangeRate: 1.0,
      );
      // One-time ¥99 expiring in 15 days — MUST NOT inflate monthlyEquivalentCny!
      await ctrl.addItem(
        category: ItemCategory.subscription,
        name: '临时季度流量包',
        expiryDate: DateTime(2026, 12, 30),
        billingMode: SubscriptionBillingMode.oneTime,
        price: 99,
        currency: 'CNY',
        exchangeRate: 1.0,
      );

      final summary = ctrl.subscriptionCostSummary(now: now);
      expect(summary.monthlyEquivalentCny, closeTo(82.0, 0.01));
      expect(summary.annualFixedCny, closeTo(984.0, 0.01));
      expect(summary.upcoming30DaysCny, closeTo(72.0, 0.01));
      expect(summary.oneTimeThisYearCny, closeTo(99.0, 0.01));
      expect(summary.activeCount, 3);

      // Editing a future-year one-time subscription must NOT inflate this year's oneTimeThisYearCny
      final futureOneTime = await ctrl.addItem(
        category: ItemCategory.subscription,
        name: '2028 长期会员',
        expiryDate: DateTime(2028, 6, 1),
        billingMode: SubscriptionBillingMode.oneTime,
        price: 500,
      );
      await ctrl.updateItem(
        futureOneTime.copyWith(note: '已备注', exchangeRate: double.nan, price: double.infinity),
      );
      final afterEdit = ctrl.subscriptionCostSummary(now: now);
      expect(afterEdit.oneTimeThisYearCny, closeTo(99.0, 0.01));
      final stored = ctrl.allItems.firstWhere((i) => i.id == futureOneTime.id);
      expect(stored.price, isNull);
      expect(stored.exchangeRate.isFinite, isTrue);
    });
  });
}
