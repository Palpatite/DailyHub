# DailyHub M1（核心壳子与身体管理）实施计划

> **执行规范**：按任务顺序使用 `superpowers:executing-plans` 与 `superpowers:test-driven-development` 逐项落实，每完成一步勾选复选框（`- [x]`）并提交一次干净的 Git Commit。

**目标**：在 `E:\Project\Android Project\First` 从零搭出 DailyHub 的第一个可运行里程碑（M1）：具备 Streak 级极简深浅视觉主题、本地 Hive 离线存储、预埋同步字段的数据模型，以及完整的「身体管理」模块（体重趋势图、极简饮食记录、Streak 风格习惯打卡）。

**架构**：采用按功能分模块的 Flutter 结构（`app/`、`core/`、`features/body/`、`features/settings/`），状态管理使用 `Provider`（`ChangeNotifier`），本地持久化使用 `hive_ce_flutter` 存 JSON Map。所有业务记录统一包含 `id`、`updatedAt`（UTC 毫秒）与 `deletedAt` 软删除墓碑，`Habit.completions` 按日记录 `{done, updatedAt}`，确保 M4 接入 S3 同步时零迁移。

**技术栈**：Flutter 3.50+ / Dart 3.14+、`provider`、`hive_ce_flutter`、`lucide_icons_flutter`、`fl_chart`、`image_picker`、`intl`、`uuid`、`path_provider`。

**对应设计文档**：`E:\Project\Android Project\First\docs\superpowers\specs\2026-12-25-daily-hub-design.md`（本计划覆盖 M1；M1 跑通验收后，再依次为 M2 物品提醒、M3 MD/PDF 查看器、M4 S3 同步编写各自的中文专项计划。）

## 全局约束

- 应用展示名：`DailyHub`；Dart 包名：`daily_hub`；Android 永久 `applicationId`：`com.yangzhiyu.dailyhub`。
- Flutter 3.50+ / Dart 3.14+；目标平台：`android` 与 `windows`。
- Clean-Room 独立实现：全部代码与样式从零编写，不复制 `InlitX/streak` 的任何源码文件。
- 本地优先存储：通过 Hive 存 JSON Map；所有业务实体均含 `id`、`updatedAt`（UTC 毫秒）及可空 `deletedAt`（UTC 毫秒）。
- 极简视觉体系：浅色/深色/跟随系统主题、`AppTokens`（`ThemeExtension`）、1px 淡描边卡片、`lucide_icons_flutter` 图标、默认克莱因蓝强调色（`0xFF002FA7`）、关闭生硬水波纹（`NoSplash.splashFactory`）。

## 重点审查风险（Review Focus）

- **软删除墓碑泄露到界面或图表**：软删除 `WeightEntry`、`MealEntry` 或 `Habit` 时，必须在 Hive 中保留带 `deletedAt` 的墓碑（供 M4 S3 同步传播删除），同时立即从界面列表、图表与差值计算中隐藏。*（由任务 3、4、5 的测试守卫）*
- **补录历史体重或同日多次称重**：补录过去的体重或同一天记两次体重时，必须按 `recordedAt` 时间顺序排序，`latest`、`deltaFromPrevious` 与折线图点位均以时间为准，而非录入顺序。*（由任务 3 的测试守卫）*
- **习惯连续天数计算与取消打卡同步**：昨天已打卡、今天尚未打卡时，`currentStreak` 仍须显示截至昨天的连续天数（不能提前清零）；取消打卡时必须保留该日期键并写入 `done: false` 与更新的 `updatedAt`，不能直接删键。*（由任务 5 的测试守卫）*
- **0 条或 1 条体重数据时的图表渲染**：体重记录为空或仅 1 条时，`WeightTrendCard` 必须优雅渲染空态或单点态，不能触发 `fl_chart` 的 `minX == maxX` 断言崩溃。*（由任务 6 的测试守卫）*
- **重启后数据与设置持久化**：深浅主题、强调色以及全部身体记录（含 `updatedAt`、`deletedAt`、`CompletionRecord`）关闭并重新打开 `LocalStore` 后必须完整还原。*（由任务 2、3、4、5 的测试守卫）*

---

### 任务 1：初始化 Flutter 工程与基础依赖

**涉及文件**：
- 创建：`E:\Project\Android Project\First\pubspec.yaml`（通过 `flutter create` 生成并补充依赖）
- 修改：`android/app/src/main/AndroidManifest.xml`、`windows/runner/main.cpp`
- 测试：`test/widget_test.dart`

**接口产出**：
- 已初始化 Git 的 Flutter 工程（包名 `daily_hub`，Android ID `com.yangzhiyu.dailyhub`，支持 Android + Windows），M1 所需依赖全部拉取完成。

- [ ] **步骤 1**：在 `E:\Project\Android Project\First` 执行 `git init` 与 `flutter create --org com.yangzhiyu --project-name daily_hub --platforms=android,windows .`。
- [ ] **步骤 2**：在 `pubspec.yaml` 中加入 M1 依赖（`provider`、`hive_ce_flutter`、`lucide_icons_flutter`、`fl_chart`、`image_picker`、`intl`、`uuid`、`path_provider`），并将 Android 与 Windows 窗口标题改为 `DailyHub`。
- [ ] **步骤 3**：运行 `flutter pub get` 与 `flutter test`，确认依赖拉取成功且基线测试通过。
- [ ] **步骤 4**：提交 Git Commit：`chore: scaffold daily_hub Flutter project for Android and Windows`。

---

### 任务 2：核心本地存储、同步原语、视觉主题体系与设置状态

**涉及文件**：
- 创建：`lib/core/models/syncable.dart`
- 创建：`lib/core/database/local_store.dart`
- 创建：`lib/app/theme/app_palette.dart`、`lib/app/theme/app_tokens.dart`、`lib/app/theme/app_theme.dart`
- 创建：`lib/core/widgets/hub_card.dart`、`lib/core/widgets/hub_button.dart`、`lib/core/widgets/hub_sheet.dart`
- 创建：`lib/features/settings/state/settings_controller.dart`
- 测试：`test/core/local_store_and_settings_test.dart`

**接口产出**：
- `dayKeyOf(DateTime)`（`YYYY-MM-DD`）、`nowUtcMs()`
- `LocalStore`：`init()`、`initForTest(String path)`、`close()`、`readSetting<T>`、`writeSetting`、`readBoxMaps`、`putBoxMap`，Box 常量 `weightsBox`/`mealsBox`/`habitsBox`/`settingsBox`
- `AppPalette`（默认克莱因蓝 `0xFF002FA7` 与精选色板）、`AppTokens`（`context.tokens` / `context.colors`）、`AppTheme.light` / `AppTheme.dark`
- 复用积木：`HubCard`、`HubButton`、`showHubSheet<T>`
- `SettingsController extends ChangeNotifier`：`themeMode`、`accentColor`、`setThemeMode`、`setAccentColor`

- [ ] **步骤 1**：编写失败测试 `test/core/local_store_and_settings_test.dart`，覆盖 `dayKeyOf` 补零、`LocalStore` 重开持久化、`SettingsController` 默认值及持久化通知。
- [ ] **步骤 2**：运行 `flutter test test/core/local_store_and_settings_test.dart` 确认失败。
- [ ] **步骤 3**：实现 `syncable.dart`、`local_store.dart`、主题三件套、通用 UI 积木三件套及 `SettingsController`。
- [ ] **步骤 4**：运行测试确认全部通过。
- [ ] **步骤 5**：提交 Git Commit：`feat: add LocalStore, theme tokens, core widgets, and SettingsController`。

---

### 任务 3：身体管理 — 体重数据模型与状态控制器

**涉及文件**：
- 创建：`lib/features/body/data/weight_entry.dart`
- 创建：`lib/features/body/state/weight_controller.dart`
- 测试：`test/features/body/weight_controller_test.dart`

**接口产出**：
- `WeightRange`（`days7` / `days30` / `days90` / `all`）
- `WeightEntry`（`id`, `recordedAt`, `weightKg`, `note`, `updatedAt`, `deletedAt`, `isDeleted`, `copyWith`, `toMap`, `fromMap`）
- `WeightController`：`entries`（按时间升序，仅未删）、`latest`、`deltaFromPrevious`、`entriesForRange`、`add`、`update`、`softDelete`、`reload`

- [ ] **步骤 1**：编写失败测试 `test/features/body/weight_controller_test.dart`，覆盖补录历史记录时间排序、同日多条记录、区间筛选、软删除墓碑保留。
- [ ] **步骤 2**：运行测试确认失败。
- [ ] **步骤 3**：实现 `WeightEntry` 与 `WeightController`。
- [ ] **步骤 4**：运行测试确认全部通过。
- [ ] **步骤 5**：提交 Git Commit：`feat(body): add WeightEntry model and WeightController with soft-delete`。

---

### 任务 4：身体管理 — 极简饮食模型与状态控制器

**涉及文件**：
- 创建：`lib/features/body/data/meal_entry.dart`
- 创建：`lib/features/body/state/meals_controller.dart`
- 测试：`test/features/body/meals_controller_test.dart`

**接口产出**：
- `MealType`（`breakfast` / `lunch` / `dinner` / `snack`）
- `MealEntry`（`id`, `eatenAt`, `mealType`, `note`, `imageLocalPath`, `imageRemoteKey`, `updatedAt`, `deletedAt`, `isDeleted`, `copyWith`, `toMap`, `fromMap`）
- `MealsController`：`entries`、`mealsForDay`、`mealsGroupedByDay`、`add`、`update`、`softDelete`、`reload`

- [ ] **步骤 1**：编写失败测试 `test/features/body/meals_controller_test.dart`，覆盖按天倒序分组、单日餐次升序、图片路径持久化及软删除墓碑。
- [ ] **步骤 2**：运行测试确认失败。
- [ ] **步骤 3**：实现 `MealEntry` 与 `MealsController`。
- [ ] **步骤 4**：运行测试确认全部通过。
- [ ] **步骤 5**：提交 Git Commit：`feat(body): add MealEntry model and MealsController`。

---

### 任务 5：身体管理 — Streak 风格习惯模型与状态控制器

**涉及文件**：
- 创建：`lib/features/body/data/habit.dart`
- 创建：`lib/features/body/state/habits_controller.dart`
- 测试：`test/features/body/habits_controller_test.dart`

**接口产出**：
- `CompletionRecord`（`done`, `updatedAt`, `toMap`, `fromMap`）
- `Habit`（`id`, `name`, `icon`, `colorValue`, `completions`, `archived`, `createdAt`, `updatedAt`, `deletedAt`, `isCompletedOn`, `currentStreak`, `bestStreak`）
- `HabitsController`：`activeHabits`、`create`、`update`、`toggleDay`、`softDelete`、`reload`

- [ ] **步骤 1**：编写失败测试 `test/features/body/habits_controller_test.dart`，覆盖昨日续连不断档、历史最长连续天数、取消打卡保留键并推进 `updatedAt`、软删除墓碑。
- [ ] **步骤 2**：运行测试确认失败。
- [ ] **步骤 3**：实现 `CompletionRecord`、`Habit` 与 `HabitsController`。
- [ ] **步骤 4**：运行测试确认全部通过。
- [ ] **步骤 5**：提交 Git Commit：`feat(body): add Habit model with per-day sync records and streak math`。

---

### 任务 6：身体管理界面 — 体重折线图、习惯热力图与极简饮食弹窗

**涉及文件**：
- 创建：`lib/features/body/widgets/weight_trend_card.dart`、`weight_sheet.dart`
- 创建：`lib/features/body/widgets/habits_section.dart`、`habit_sheet.dart`
- 创建：`lib/features/body/widgets/meals_section.dart`、`meal_sheet.dart`
- 创建：`lib/features/body/pages/body_page.dart`
- 测试：`test/features/body/body_page_test.dart`

**接口产出**：
- `BodyPage`：整合体重趋势卡片（含 0 点空态与 1 点防崩溃保护、区间切换）、习惯打卡卡片（含一键勾选、连续天数、14 天迷你热力格子）、今日饮食时间线（含可选图片缩略图）及各自快捷录入底部弹窗。

- [ ] **步骤 1**：编写失败 Widget 测试 `test/features/body/body_page_test.dart`，覆盖 0 条/1 条体重渲染、点击习惯打卡更新连续天数、饮食记录展示。
- [ ] **步骤 2**：运行测试确认失败。
- [ ] **步骤 3**：实现 `BodyPage` 及 6 个业务组件。
- [ ] **步骤 4**：运行测试确认全部通过。
- [ ] **步骤 5**：提交 Git Commit：`feat(body): build BodyPage with weight chart, habit heatmap, and diet log UI`。

---

### 任务 7：应用总外壳、设置页、全局接线与整体验收

**涉及文件**：
- 创建：`lib/features/settings/pages/settings_page.dart`
- 创建：`lib/app/home_shell.dart`、`lib/app/daily_hub_app.dart`
- 修改：`lib/main.dart`、`test/widget_test.dart`

**接口产出**：
- 完整可运行的 `DailyHub` M1 应用：4 Tab 响应式外壳（手机底部导航栏 / 宽屏左侧栏：`身体 / 物品 / 工具 / 设置`）、设置页深浅主题与强调色实时切换、M2/M3/M4 清晰占位页。

- [ ] **步骤 1**：在 `test/widget_test.dart` 编写端到端集成测试，覆盖默认进入「身体」页、切换「设置」页改深色模式、切换「物品/工具」占位页无异常。
- [ ] **步骤 2**：运行测试确认失败。
- [ ] **步骤 3**：实现 `SettingsPage`、`HomeShell`、`DailyHubApp` 与 `main.dart`。
- [ ] **步骤 4**：运行 `flutter analyze`、`flutter test` 与 `flutter build windows --debug`，确认全绿且成功编译出 `daily_hub.exe`。
- [ ] **步骤 5**：提交 Git Commit：`feat: wire DailyHubApp, HomeShell, and SettingsPage for M1 release`。
