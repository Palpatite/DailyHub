# DailyHub（基于 Streak 个人定制版）实施计划

> **执行规范**：按任务顺序使用 `superpowers:executing-plans` 与 `superpowers:test-driven-development` 在 `E:\Project\Android Project\DailyHub-Streak` 的独立分支 `feat/dailyhub-streak` 上逐项落实，每项先写失败测试再实现并提交。

**目标**：从干净的原版 `InlitX/streak` 复制一份独立工程（展示名 `DailyHub`、Android `applicationId = com.yangzhiyu.dailyhub`、Windows 独立数据目录 `daily_hub_streak`），100% 沿用原版 Classic 视觉与动效，精准完成【计划】删除、【今天】顶栏文档入口与 `+ 新增` 展开菜单 + 身体数据两级视图、【随记】Markdown 双向待办（Android SAF + Windows 直读写）与物品临期管理，以及【统计】页 `MyRoom` 下 4 维度可视化。

**对应设计文档**：`E:\Project\Android Project\DailyHub-Streak\docs\superpowers\specs\2026-12-26-streak-personal-edition-design.md`

## 全局约束

- 应用名 `DailyHub`、Android `applicationId = "com.yangzhiyu.dailyhub"`（保持原 Kotlin `namespace = "com.streak.app"` 避免破坏 46 个原生文件）、Windows 独立数据目录 `daily_hub_streak`。
- UI 与动效严格沿用原版 Streak（以 Classic 经典模式为核心重点；Minimal / Express 保持不崩溃）。
- 保留原版习惯打卡、专注番茄钟、MyRoom、原版习惯统计图表与桌面小组件底层不破坏；本轮暂不做 S3 云端同步。
- 新增 Hive Box（`weights` / `meals` / `items`）统一带 `id`、`updatedAt`、`deletedAt`，并纳入原生 `.zip` 备份与清除数据流程。

## 重点审查风险（Review Focus）

- **独立身份数据隔离**：Android `applicationId` 与 Windows 数据目录必须与原版 Streak 完全隔离，确保双 App 并存互不污染。*（任务 1 守卫）*
- **Markdown 双向待办写回安全**：勾选/新增/删除待办写回 `.md` 时不得破坏非待办行、编码或换行，Android SAF 必须持有持久化读写权限。*（任务 4 守卫）*
- **药品开封后失效日与临期统一口径**：同时填开封日与有效天数时必须取 `min(原到期日, 开封日 + 有效天数)`，全站统一按 `0 <= daysRemaining <= remindDaysBefore` 判定临期。*（任务 2 守卫）*
- **0/1 条体重或空数据图表不崩溃**：体重折线图、饮食热力图与物品到期柱状图在空数据或单点下均须优雅展示。*（任务 3、6 守卫）*
- **物品通知 ID 与习惯提醒不冲突**：物品提醒必须使用独立通知频道与独立 ID 命名空间，归档/删除时准确取消。*（任务 2 守卫）*

---

### 任务 1：干净复制原版 Streak、独立身份配置与底栏删改

**涉及文件**：
- 复制：`E:\Project\GitHub\streak` 干净 HEAD → `E:\Project\Android Project\DailyHub-Streak`
- 修改：`pubspec.yaml`、`lib/core/routing/app_navigator.dart`、`lib/core/utils/app_dirs.dart`、`android/app/build.gradle.kts`、`android/settings.gradle.kts`、`android/build.gradle.kts`、`android/gradle.properties`、`android/app/src/main/AndroidManifest.xml`、`windows/runner/main.cpp`
- 修改：`lib/app/home_shell.dart`、`lib/features/settings/pages/settings_page.dart`（删 `_Tab.plan`、【随记】常驻底栏并显示为“随记”）

- [ ] **步骤 1**：从 `E:\Project\GitHub\streak` 的干净 HEAD 导出代码到 `E:\Project\Android Project\DailyHub-Streak`（不带之前实验改动），初始化 Git 并切到 `feat/dailyhub-streak`。
- [ ] **步骤 2**：配置独立应用名 `DailyHub`、`applicationId = "com.yangzhiyu.dailyhub"`、Windows 独立数据目录 `daily_hub_streak`，补齐 Flutter 3.50 兼容与本机 Android Gradle 镜像/SDK/NDK/CMake 配置，在 `pubspec.yaml` 加入 `flutter_markdown_plus` 与 `pdfrx: ^3.0.0`。
- [ ] **步骤 3**：删除 `HomeShell` 中 `_Tab.plan` 入口，将 `_Tab.todos` 固定常驻并显示为「随记」，移除设置页失效的计划/隐藏待办开关。
- [ ] **步骤 4**：运行 `flutter pub get`、`dart analyze lib/app/home_shell.dart` 验证无错并提交。

---

### 任务 2：扩展 `LocalStore`、体重/饮食/物品模型与控制器、备份与通知

**涉及文件**：
- 修改：`lib/core/database/local_store.dart`、`lib/services/backup_archive.dart`、`lib/services/backup_service.dart`、`lib/services/notification_service.dart`
- 创建：`lib/features/body/data/weight_entry.dart`、`meal_entry.dart`、`lib/features/body/state/weight_controller.dart`、`meals_controller.dart`
- 创建：`lib/features/items/data/tracked_item.dart`、`lib/features/items/state/items_controller.dart`
- 测试：`test/dailyhub/body_and_items_test.dart`

- [ ] **步骤 1**：编写失败测试覆盖体重排序/`NaN` 校验/区间筛选、饮食按日分组、药品 `openedDate + paoDays` 生效到期日计算、统一临期判定与紧急度排序、备份包含新数据。
- [ ] **步骤 2**：运行测试确认失败（RED）。
- [ ] **步骤 3**：实现模型、控制器、`LocalStore` 新 Box、`.zip` 备份扩展与独立频道物品通知调度。
- [ ] **步骤 4**：运行测试确认通过（GREEN）并提交。

---

### 任务 3：【今天】页改造（顶栏文档按钮 / `+ 新增` 展开菜单 / 身体数据两级视图与详情页）

**涉及文件**：
- 创建：`lib/features/body/widgets/weight_sheet.dart`、`meal_sheet.dart`、`body_today_cards.dart`、`lib/features/body/pages/weight_details_page.dart`、`meal_details_page.dart`
- 创建：`lib/features/items/widgets/item_sheet.dart`
- 修改：`lib/features/habits/pages/home_page.dart`
- 测试：`test/dailyhub/body_today_cards_test.dart`

- [ ] **步骤 1**：编写失败 Widget 测试覆盖体重/饮食卡片在周/月/年视图下渲染（含空态与单点保护）与点击回调。
- [ ] **步骤 2**：运行测试确认失败（RED）。
- [ ] **步骤 3**：在 `HomePage` 顶栏替换原笔记按钮为文档查看入口、将 `+ 新增` 改为 Streak 原生风格 5 项展开菜单、在 `_ViewSelector` 下方加入 `[ 习惯 | 身体数据 ]` 滑动胶囊及 `[ 全部 | 体重 | 饮食 ]` 二级筛选与卡片，完成体重/饮食详情可视化页与 3 个新建表单。
- [ ] **步骤 4**：运行测试确认通过（GREEN）并提交。

---

### 任务 4：【随记】页改造（Markdown 双向待办 + Android SAF 读写 + 物品临期区）

**涉及文件**：
- 创建：`lib/features/todos/data/markdown_todo_parser.dart`、`lib/services/saf_file_service.dart`、`lib/features/todos/state/markdown_todos_controller.dart`
- 修改：`android/app/src/main/kotlin/com/streak/app/MainActivity.kt`（扩展 `streak/saf_file` 通道）
- 修改：`lib/features/todos/pages/todos_page.dart`
- 测试：`test/dailyhub/markdown_todos_test.dart`

- [ ] **步骤 1**：编写失败测试覆盖 `MarkdownTodoParser`（解析、勾选切换、新增、删除、保留非待办行）与 `MarkdownTodosController` 文件双向同步。
- [ ] **步骤 2**：运行测试确认失败（RED）。
- [ ] **步骤 3**：实现解析器、SAF 通道与 Windows 文件读写服务、`MarkdownTodosController` 及新版【随记】页面（上方 Markdown 待办 + 下方物品临期与过保筛选区）。
- [ ] **步骤 4**：运行测试确认通过（GREEN）并提交。

---

### 任务 5：PDF / Markdown 纯查看器接入

**涉及文件**：
- 创建：`lib/features/tools/data/opened_document.dart`、`lib/features/tools/pages/markdown_viewer_page.dart`、`lib/features/tools/widgets/pdf_outline_sheet.dart`、`lib/features/tools/pages/pdf_viewer_page.dart`、`lib/features/tools/document_opener.dart`
- 测试：`test/dailyhub/document_viewers_test.dart`

- [ ] **步骤 1**：编写失败测试覆盖后缀识别、Markdown 渲染与字号调节、PDF 嵌套目录与页码边界校验。
- [ ] **步骤 2**：运行测试确认失败（RED）。
- [ ] **步骤 3**：实现适配 Streak 主题的 `MarkdownViewerPage`、`PdfViewerPage`（`pdfrx 3.x`）与 `PdfOutlineSheet`，接入【今天】顶栏文档按钮。
- [ ] **步骤 4**：运行测试确认通过（GREEN）并提交。

---

### 任务 6：【统计】页 `MyRoom` 下四维度可视化

**涉及文件**：
- 创建：`lib/features/statistics/widgets/weight_stats_view.dart`、`meal_stats_view.dart`、`item_stats_view.dart`
- 修改：`lib/features/statistics/pages/statistics_page.dart`
- 测试：`test/dailyhub/stats_views_test.dart`

- [ ] **步骤 1**：编写失败 Widget 测试覆盖体重/饮食/物品三种统计视图在空数据与有数据下的渲染及物品二级筛选（全部 / 药品 / 电子产品）。
- [ ] **步骤 2**：运行测试确认失败（RED）。
- [ ] **步骤 3**：在 `StatisticsPage` 的 `RoomEntry()` 下方接入 `[ 习惯 | 体重 | 饮食 | 物品信息 ]` 维度切换（选习惯保持原版不动，选体重/饮食隐藏二级条，选物品显示 `全部/药品/电子产品`）并实现三套 Streak 原生风格可视化组件。
- [ ] **步骤 4**：运行测试确认通过（GREEN）并提交。

---

### 任务 7：全局接线、全量验证、独立分支总审查与出包验证

**涉及文件**：
- 修改：`lib/main.dart`、`lib/app/home_shell.dart`（前台恢复自动刷新 Markdown 待办）

- [ ] **步骤 1**：在 `lib/main.dart` 挂载 `WeightController`、`MealsController`、`ItemsController`、`MarkdownTodosController` 与物品通知初始化。
- [ ] **步骤 2**：运行全量 `flutter test test/dailyhub/`、`dart analyze`、Windows Debug 编译与 Android Release APK 编译。
- [ ] **步骤 3**：派发独立 `pro` 审查代理做整分支总审查，完成修复轮与最终验证，合入 `main`。
