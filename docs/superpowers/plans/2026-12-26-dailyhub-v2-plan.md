# DailyHub v2.0（S3 同步 / 饮食热量 / 查看器增强 / 瘦身 / 安卓小组件）实施计划

> **执行规范**：在 `feat/dailyhub-v2` 分支按 `superpowers:executing-plans` + `superpowers:test-driven-development` 逐任务推进，每项先写失败测试（RED）再实现通过（GREEN）并提交，全部完成后派发独立 `pro` 整分支审查，通过后产出 Windows Release + Android Release APK。

**对应设计文档**：`E:\Project\Android Project\DailyHub-Streak\docs\superpowers\specs\2026-12-26-dailyhub-v2-design.md`

## 重点审查风险（Review Focus）

- **S3 密钥隔离**：`secretAccessKey` 绝对不能出现在任何 S3 远端 JSON 或本地 `.zip` 备份中。
- **腾讯云 COS SigV4 签名与图片内容寻址去重**：虚拟主机风格与 Path-Style 均须正确签名；饮食图片上传必须按内容哈希去重，避免重复流量与空路径崩溃。
- **数据变更 5 秒防抖自动推与启动/定时同步互斥**：防止并发 `syncNow()` 重入写坏状态或死循环触发防抖。
- **Android 桌面小组件直接勾选 Markdown 待办（SAF 写回）**：后台 `BroadcastReceiver` / Coroutine 写回 SAF `.md` 必须按文本+行号匹配，不破坏非待办行、代码块与外部编辑。
- **PDF 夜间反色绝不自动开启**：必须默认 `false`，仅由用户点击手动开关切换。

---

### 任务 1：饮食热量（kcal）、每日热量目标、分餐视图与照片放大预览

**涉及文件**：
- 修改：`lib/features/body/data/meal_entry.dart`、`lib/features/body/state/meals_controller.dart`、`lib/features/body/widgets/meal_sheet.dart`、`lib/features/body/widgets/body_today_cards.dart`、`lib/features/body/pages/meal_details_page.dart`、`lib/features/statistics/widgets/meal_stats_view.dart`、`lib/features/statistics/widgets/weight_stats_view.dart`、`lib/features/statistics/widgets/item_stats_view.dart`、`lib/features/habits/state/habits_controller.dart`
- 测试：`test/dailyhub/v2_calories_and_stats_test.dart`

- [ ] **步骤 1**：编写失败测试覆盖 `MealEntry.calories` 序列化与旧数据兼容、每日总热量/分餐热量统计、热量目标读写、备份 `updatedAt` 冲突合并、年份口径统计。
- [ ] **步骤 2**：实现 `calories` 字段、热量目标设置、饮食详情页分餐展示与图片全屏缩放预览，以及饮食/体重/物品统计小修。
- [ ] **步骤 3**：运行测试与分析通过并提交。

---

### 任务 2：设置页与功能瘦身（删 MyRoom / Express / 桌面灵动岛 / 支持 / 笔记 / 外部导入）

**涉及文件**：
- 修改：`lib/main.dart`、`lib/features/settings/state/settings_controller.dart`、`lib/features/settings/pages/settings_page.dart`、`lib/features/settings/pages/app_style_page.dart`、`lib/features/habits/pages/home_page.dart`、`lib/features/statistics/pages/statistics_page.dart`、`lib/app/home_shell.dart`、`windows/runner/island_window.cpp`
- 测试：`test/dailyhub/v2_slimming_test.dart`

- [ ] **步骤 1**：编写失败测试验证 `appStyle == 2` 自动回落 Classic、统计页不再包含 `RoomEntry`、偏好设置不含笔记/灵动岛/MyRoom 开关。
- [ ] **步骤 2**：移除 MyRoom 入口与金币动效、删去 Express 选项与回落处理、关闭 Windows Desk Island、移除【支持】卡片与【数据】页「从其他应用导入」卡片。
- [ ] **步骤 3**：运行测试与分析通过并提交。

---

### 任务 3：PDF / Markdown 纯查看器增强（最近历史 / 续读页码 / 手动反色 / 页码直达）

**涉及文件**：
- 创建：`lib/features/tools/data/reader_prefs.dart`
- 修改：`lib/features/tools/document_opener.dart`、`lib/features/tools/pages/pdf_viewer_page.dart`、`lib/features/tools/pages/markdown_viewer_page.dart`
- 测试：`test/dailyhub/v2_reader_prefs_test.dart`

- [ ] **步骤 1**：编写失败测试覆盖最近 6 条阅读历史去重与清空、PDF 页码记忆、Markdown 字号记忆、PDF 夜间反色默认 `false` 且手动可切换、链接点击异常捕获。
- [ ] **步骤 2**：实现 `ReaderPrefs`、顶栏文档快速续读弹层、PDF 页码恢复/手动反色滤镜/点击页码直达弹窗，以及 Markdown 字号持久化与安全链接打开。
- [ ] **步骤 3**：运行测试与分析通过并提交。

---

### 任务 4：S3 云端多端同步（腾讯云 COS 预设 + 饮食图片去重 + 启动/定时/5秒防抖自动推）

**涉及文件**：
- 修改：`pubspec.yaml`（显式声明 `http`）、`android/app/src/main/AndroidManifest.xml`（补 `INTERNET` 权限）、`lib/services/backup_archive.dart`（确保 S3 密钥不在备份白名单）、`lib/features/body/widgets/meal_sheet.dart`（照片按内容哈希命名）
- 创建：`lib/services/s3/s3_config.dart`、`s3_signer.dart`、`s3_client.dart`、`sync_merger.dart`、`sync_service.dart`
- 创建：`lib/features/sync/state/sync_controller.dart`、`lib/features/sync/widgets/s3_config_sheet.dart`、`s3_sync_card.dart`
- 修改：`lib/features/settings/pages/settings_page.dart`、`lib/main.dart`、`lib/app/home_shell.dart`
- 测试：`test/dailyhub/v2_s3_sync_test.dart`

- [ ] **步骤 1**：编写失败测试覆盖腾讯云 COS 预设 Endpoint 构造、SigV4 签名与请求头、习惯/体重/饮食（含热量与图片哈希）/物品双向时间戳合并与软删除、图片去重上传与缺图按需下载、5 秒防抖与防重入锁、密钥不泄露到远端/备份。
- [ ] **步骤 2**：实现全套 S3 同步服务、控制器（接入 `LocalStore.onChanged` 5 秒防抖 + 启动同步 + 定时同步）及 Streak 风格【设置 → 数据】S3 同步卡片与配置弹层。
- [ ] **步骤 3**：运行测试与分析通过并提交。

---

### 任务 5：安卓桌面小组件升级（随记直接勾选回写 SAF + 日常总览 + 物品临期专享）

**涉及文件**：
- 修改：`lib/services/todos_widget_service.dart`、`lib/services/home_widget_service.dart`、`lib/features/todos/state/markdown_todos_controller.dart`、`lib/features/body/state/weight_controller.dart`、`meals_controller.dart`、`lib/features/items/state/items_controller.dart`
- 修改：`android/app/src/main/res/values/strings.xml`、`android/app/src/main/AndroidManifest.xml`、`android/app/src/main/kotlin/com/streak/app/TodosWidget.kt`、`TodosPayload.kt`、`WidgetActionReceiver.kt`、`GlanceWidgets.kt`、`MainActivity.kt`（SAF 写权限不足提示）
- 创建：`lib/services/daily_widget_service.dart`、`android/app/src/main/kotlin/com/streak/app/DailyOverviewWidget.kt`、`DailyOverviewWidgetProvider.kt`、`ItemExpiryWidget.kt`、`ItemExpiryWidgetProvider.kt`、`android/app/src/main/res/xml/daily_overview_widget_info.xml`、`item_expiry_widget_info.xml`
- 测试：`test/dailyhub/v2_widgets_payload_test.dart`

- [ ] **步骤 1**：编写失败测试覆盖随记小组件 Payload（Markdown 待办 + SAF URI + 临期摘要）、日常总览小组件 Payload（最新体重/涨跌/今日热量/热量目标/紧急物品）与物品临期小组件 Payload 编码。
- [ ] **步骤 2**：实现 Dart 侧小组件实时同步服务 + Android Glance 原生小组件（含随记小组件桌面直接勾选后台写回 SAF `.md`、日常总览 2×2/4×2、物品临期专享清单）。
- [ ] **步骤 3**：运行测试与分析通过并提交。

---

### 任务 6：全量回归验证、独立 `pro` 分支总审查、Windows Release 与 Android Release APK 出包

- [ ] **步骤 1**：运行全套 `flutter test` 与 `dart analyze`。
- [ ] **步骤 2**：派发独立 `pro` 审查代理对 `feat/dailyhub-streak..HEAD` 做整分支审查，按 TDD 完成一轮修复。
- [ ] **步骤 3**：编译 **Windows Release 版**（可直接双击运行）与 **Android Release APK**，核验合并清单与产物，更新 Obsidian 复盘笔记。
