# DailyHub M2（Streak 质感视觉动效升级 + 物品过保/临期与本地通知）实施计划

> **执行规范**：按任务顺序使用 `superpowers:executing-plans` 与 `superpowers:test-driven-development` 在分支 `m2-items-notifications` 上逐项落实，每项先写失败测试再实现并提交。

**目标**：在已合入 `main` 的 M1 基础上完成两件事：(1) 全面向原版 Streak 的深浅层级配色与物理弹簧动效靠齐；(2) 完整交付 M2「物品管理（电子产品过保 + 药品临期）」与 Android 本地通知提醒及首页预警条联动。

**架构**：延续 `Provider` + `Hive`（JSON Map + 软删除墓碑）架构；新增 `HubMotion` 物理弹簧动效体系与 `LocalStore.itemsBox`；本地通知采用可注入的 `NotificationBackend` 抽象层，单元测试直测调度规则，Android 端通过 `flutter_local_notifications` + `timezone` 调度真实系统通知，Windows 端优雅降级。

**对应设计文档**：`E:\Project\Android Project\First\docs\superpowers\specs\2026-12-25-daily-hub-design.md`

## 全局约束

- 应用名 `DailyHub`、包名 `daily_hub`、Android ID `com.yangzhiyu.dailyhub`。
- Clean-Room 独立编写：参考 Streak 的配色层次与弹簧物理手感，不复制任何 GPLv3 源码文件。
- 所有 `TrackedItem` 均内置 `id`、`updatedAt`、`deletedAt` 软删除墓碑，为 M4 S3 同步做好准备。

## 重点审查风险（Review Focus）

- **自然日剩余天数计算跨时区/小时偏差**：今天 23:59 与明天 00:01 的到期差必须是 1 天而非 0 天，必须归零到纯日历日期 `DateTime(y, m, d)` 计算 `daysRemaining`。*（由任务 2 测试守卫）*
- **已归档或已软删除物品绝不触发提醒与预警**：归档或软删除物品必须立即从 `urgentItems` 与活跃列表消失，并取消已调度的本地通知。*（由任务 2、3 测试守卫）*
- **提醒日期已过时的通知调度**：若 `expiryDate - remindDaysBefore` 早于当前时间，不得向系统调度过去时间点导致插件抛异常。*（由任务 3 测试守卫）*
- **空状态与紧急度排序**：已过期（剩余天数 < 0）排最前，其次临期（`0 <= days <= remindDaysBefore`），最后安全项；点击首页预警条能准确切换到「物品」Tab。*（由任务 2、4、5 测试守卫）*

---

### 任务 1：Streak 质感配色层次与物理弹簧动效体系

**涉及文件**：
- 创建：`lib/app/theme/hub_motion.dart`
- 修改：`lib/app/theme/app_palette.dart`、`app_tokens.dart`、`app_theme.dart`、`lib/core/widgets/hub_card.dart`、`hub_button.dart`、`lib/features/body/widgets/habits_section.dart`、`lib/app/home_shell.dart`
- 测试：`test/core/hub_motion_test.dart`

- [ ] **步骤 1**：编写测试 `test/core/hub_motion_test.dart`，验证 `HubSpring` 在 `t=0` 为 `0`、`t=1` 接近 `1` 且具备过冲弹性（`bouncy` 曲线中段值 > 1.0）。
- [ ] **步骤 2**：运行测试确认失败（RED）。
- [ ] **步骤 3**：实现 `HubMotion`（物理弹簧曲线、时长与圆角常量），升级深色 4 阶层级配色（`#0D0D0D` / `#141414` / `#1A1A1A` / `#232326`）、卡片/按钮按压微缩放反馈、习惯打卡弹性缩放与 Tab 平滑切换动效。
- [ ] **步骤 4**：运行全量测试确认通过（GREEN）并提交。

---

### 任务 2：物品过保/临期模型（`TrackedItem`）与控制器（`ItemsController`）

**涉及文件**：
- 修改：`lib/core/database/local_store.dart`（新增 `itemsBox`）
- 创建：`lib/features/items/data/tracked_item.dart`
- 创建：`lib/features/items/state/items_controller.dart`
- 测试：`test/features/items/items_controller_test.dart`

- [ ] **步骤 1**：编写失败测试，覆盖纯日历日 `daysRemaining`、`ExpiryStatus`（已过期/临期/安全）、紧急度排序、`urgentItems` 过滤归档与软删除、重启持久化。
- [ ] **步骤 2**：运行测试确认失败（RED）。
- [ ] **步骤 3**：实现 `TrackedItem`、`ItemsController` 及 `LocalStore.itemsBox`。
- [ ] **步骤 4**：运行测试确认通过（GREEN）并提交。

---

### 任务 3：本地通知调度服务（`NotificationService`）

**涉及文件**：
- 修改：`pubspec.yaml`（添加 `flutter_local_notifications`、`timezone`）
- 修改：`android/app/src/main/AndroidManifest.xml`（补充通知权限声明）
- 创建：`lib/services/notification_service.dart`
- 修改：`lib/features/items/state/items_controller.dart`（注入可选 `NotificationService`，在增改删归档与 `reload` 时自动同步通知）
- 测试：`test/services/notification_service_test.dart`

- [ ] **步骤 1**：编写失败测试，使用内存 `FakeNotificationBackend` 验证：为未来临期日调度 09:00 通知、提醒日已过时自动跳过不报错、归档/软删除时取消对应通知 ID。
- [ ] **步骤 2**：运行测试确认失败（RED）。
- [ ] **步骤 3**：实现 `NotificationService`（支持注入后端、Android 真实调度、Windows 优雅降级）并接入 `ItemsController`。
- [ ] **步骤 4**：运行测试确认通过（GREEN）并提交。

---

### 任务 4：物品管理界面、弹窗与首页临期预警条

**涉及文件**：
- 创建：`lib/features/items/widgets/item_sheet.dart`
- 创建：`lib/features/items/widgets/expiry_banner.dart`
- 创建：`lib/features/items/pages/items_page.dart`
- 修改：`lib/features/body/pages/body_page.dart`（顶部接入 `ExpiryBanner`，支持点击回调跳转）
- 测试：`test/features/items/items_page_test.dart`

- [ ] **步骤 1**：编写失败 Widget 测试，验证分类筛选（全部 / 电子过保 / 药品临期）、倒计时红/橙/绿状态徽章、归档操作以及首页 `ExpiryBanner` 在有临期物品时显示并响应点击。
- [ ] **步骤 2**：运行测试确认失败（RED）。
- [ ] **步骤 3**：实现 `ItemSheet`、`ExpiryBanner`、`ItemsPage` 并在 `BodyPage` 接入预警条。
- [ ] **步骤 4**：运行测试确认通过（GREEN）并提交。

---

### 任务 5：全局接线、全量验证与分支总审查

**涉及文件**：
- 修改：`lib/app/home_shell.dart`、`lib/main.dart`、`test/widget_test.dart`

- [ ] **步骤 1**：更新 `test/widget_test.dart`，验证 4 Tab 切换到真实「物品」页、在有临期物品时点击首页预警条自动跳到「物品」页。
- [ ] **步骤 2**：运行测试确认失败（RED）。
- [ ] **步骤 3**：在 `main.dart` 初始化 `NotificationService` 并挂载 `ItemsController`，在 `HomeShell` 替换 M2 占位页为真实 `ItemsPage`。
- [ ] **步骤 4**：运行 `flutter analyze`、`flutter test` 与 Windows 编译验证，提交后派发独立总审查代理验收。
