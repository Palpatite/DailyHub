import 'package:daily_hub/features/body/widgets/habit_sheet.dart';
import 'package:daily_hub/features/body/widgets/habits_section.dart';
import 'package:daily_hub/features/body/widgets/meal_sheet.dart';
import 'package:daily_hub/features/body/widgets/meals_section.dart';
import 'package:daily_hub/features/body/widgets/weight_sheet.dart';
import 'package:daily_hub/features/body/widgets/weight_trend_card.dart';
import 'package:daily_hub/features/items/widgets/expiry_banner.dart';
import 'package:material_ui/material_ui.dart';

class BodyPage extends StatelessWidget {
  const BodyPage({super.key, this.onOpenItems});

  final VoidCallback? onOpenItems;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        const SliverAppBar(
          title: Text('身体与习惯'),
          floating: true,
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          sliver: SliverList.list(
            children: [
              ExpiryBanner(onTap: onOpenItems),
              WeightTrendCard(onAdd: () => showWeightSheet(context)),
              const SizedBox(height: 14),
              HabitsSection(onAdd: () => showHabitSheet(context)),
              const SizedBox(height: 14),
              MealsSection(onAdd: () => showMealSheet(context)),
            ],
          ),
        ),
      ],
    );
  }
}
