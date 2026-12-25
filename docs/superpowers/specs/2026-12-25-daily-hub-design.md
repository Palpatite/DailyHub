# DailyHub（个人日常总控台）设计文档

- **日期**：2026-12-25
- **应用名称**：`DailyHub`
- **Dart 包名**：`daily_hub`
- **Android `applicationId`**：`com.yangzhiyu.dailyhub`
- **项目路径**：`E:\Project\Android Project\First`
- **定位**：个人自用的轻量级日常管理与随手工具 App（Android + Windows 桌面端）
- **开发方式**：全新 Flutter 项目从零编写（借鉴 Streak 的极简视觉审美与模块化架构思路，严格遵循 Clean-Room 原则，不复制任何 GPLv3 源码）

---

## 1. 意图与背景（Intent & Why）

用户希望打造自己的第一个个人软件——一个管理日常方方面面、但**每个模块都保持极简克制**的“个人生活总控台”。同时，这也是用户从零系统掌握 Flutter 开发的实战项目：既要在手机和电脑上真正用起来，也要保证架构清晰、分阶段有正反馈。

---

## 2. 目标、非目标与反目标

### 目标（Goals）
1. **身体管理（高频日常）**：
   - **体重记录与可视化**：快速录入体重，按时间范围查看变化趋势折线图与近期变化量。
   - **极简饮食记录**：5 秒内完成“选餐次 + 写一句话 + 可选拍照”，按天回看。
   - **Streak 风格习惯打卡与可视化**：一键完成今日打卡，展示当前/最长连续天数与紧凑热力图。
2. **物品管理（低频录入、到期预警）**：
   - **电子产品过保记录**与**药品临期记录**。
   - App 内按临期紧急度高亮/倒计时展示，并支持 **Android 本地系统通知**提前提醒。
3. **随手工具（纯查看器）**：
   - **Markdown 查看器**：打开本地 `.md` 文件，按当前深浅主题舒适阅读。
   - **PDF 查看器（支持目录）**：打开本地 `.pdf` 文件，支持提取并展开文档目录（TOC / Outline）一键跳转章节。
4. **本地优先 + S3 同步**：
   - 所有业务数据（体重、饮食、习惯、物品）离线本地存储，断网完全可用。
   - 支持配置任意 S3 兼容对象存储（Cloudflare R2 / AWS S3 / MinIO / 阿里云 OSS 等）在多端同步业务数据与饮食图片。
5. **Streak 级极简视觉质感**：
   - 统一深浅模式、`AppTokens` 语义色、卡片 1px 淡描边、干净无衬线字体与 `lucide_icons_flutter` 图标体系。

### 非目标（Non-Goals）
- **不做文档库管理**：Markdown / PDF 模块仅做纯查看器，不管理文件夹、不做文档云同步、不做编辑器。
- **不做复杂营养/热量库**：饮食记录第一版保持极简，不做食物数据库、卡路里计算或宏量营养素分析。
- **不自建后端服务器 / 不做账号登录体系**：跨端同步完全依托用户自备的 S3 存储桶。
- **第一阶段不做 Android 桌面小组件 / Kotlin 深度原生扩展**。

### 反目标（Anti-Goals）
- **避免默认原生表单堆砌感**：哪怕功能小，界面也要克制统一，不能出现杂乱弹窗和粗糙默认样式。
- **避免“先写死本地格式，后期加 S3 推倒重来”**：所有业务实体从 M1 起就统一内置同步元数据（`id`、`updatedAt`、`deletedAt`）。
- **避免首次同步误覆盖**：新设备初次配置 S3 并同步时，绝不能把空本地库直接覆盖掉云端已有数据（必须先拉取合并再上传）。

---

## 3. 约束条件（Constraints）

- **技术栈**：Flutter 3.50+ / Dart 3.14+，目标平台为 **Android**（主力日常 + 本地通知 + 系统“用本 App 打开”）与 **Windows**（桌面端开发调试、日常查看与命令行文件参数打开）。
- **包名与标识**：展示名 `DailyHub`，Dart 包名 `daily_hub`，Android 永久 `applicationId` 为 `com.yangzhiyu.dailyhub`。
- **开源协议合规**：严格独立编写所有代码、样式与资源，不直接复制 `InlitX/streak` 的任何源码文件。
- **同步安全**：S3 Access Key / Secret Key 仅保存在设备本地，绝不写入同步到 S3 的数据文件中。

---

## 4. 方案对比与决策（Approaches）

在确定设计前，我们对比了三种实现路线：

| 方案 | 核心思路 | 优点 | 取舍 |
| :--- | :--- | :--- | :--- |
| **方案 A（已选定）**：Streak 同款轻量架构 + 分期插拔 | `Provider` + `Hive`（JSON 存储）+ 预留同步字段，按 M1→M4 四个独立里程碑逐块落地 | 与刚熟悉的 Streak 架构高度一致，学习曲线最平滑；每完成一阶段即可真机使用；数据模型天然支持 S3 合并无返工 | 工具箱与 S3 同步排在 M3/M4 落地 |
| 方案 B：SQLite（`drift`）关系型底座 | 用关系型数据库与代码生成管理表结构 | 适合超大数据量复杂聚合查询 | 引入 SQL 与 `build_runner` 样板代码，对个人日常数据属于性能过剩，新手起步阻力大 |
| 方案 C：横向铺平毛坯版 | 第一轮先同时做出 7 个小功能的简陋原型，第二轮再补样式、通知和同步 | 最早看到所有板块入口 | 前期同时处理图表/相机/PDF/MD 四类插件坑，排错噪音大，早期质感差 |

**选定结果**：采用 **方案 A**。

---

## 5. 整体架构与视觉框架

### 5.1 目录结构（借鉴 Streak 的按功能分模块结构）
```text
lib/
├── main.dart                     # 启动初始化（LocalStore、通知、MultiProvider）
├── app/
│   ├── daily_hub_app.dart        # MaterialApp 总外壳、主题与桌面端居中约束
│   ├── home_shell.dart           # 4 Tab 主框架（手机底栏 / 宽屏侧栏）
│   └── theme/
│       ├── app_palette.dart      # 主色调与中性色板
│       ├── app_tokens.dart       # ThemeExtension<AppTokens>（success/warning/danger/muted）
│       └── app_theme.dart        # 浅色/深色 ThemeData、1px 卡片描边、去水波纹
├── core/
│   ├── database/
│   │   └── local_store.dart      # Hive 本地存储统一封装（按模块分 Box）
│   ├── models/
│   │   └── syncable.dart         # 统一同步元数据约定（id, updatedAt, deletedAt）
│   └── widgets/                  # 统一公共 UI 积木（质感卡片、胶囊按钮、底部弹窗、空状态）
├── features/
│   ├── body/                     # M1：身体管理（weight / meals / habits）
│   │   ├── data/
│   │   ├── state/
│   │   ├── pages/
│   │   └── widgets/
│   ├── items/                    # M2：物品管理（电子过保 + 药品临期）
│   │   ├── data/
│   │   ├── state/
│   │   ├── pages/
│   │   └── widgets/
│   ├── tools/                    # M3：纯查看器工具箱（Markdown + PDF 带目录）
│   │   ├── pages/
│   │   └── widgets/
│   └── settings/                 # 设置、主题切换、S3 同步配置与状态
│       ├── state/
│       └── pages/
└── services/
    ├── notification_service.dart # M2：本地通知调度
    └── s3_sync_service.dart      # M4：纯 Dart S3 SigV4 同步引擎
```

### 5.2 主界面导航布局（草图）
```text
+-----------------------------------+
|  今日 / 身体               [+ 记录] |   <- 顶部简洁标题 + 快捷录入
+-----------------------------------+
|  [!] 临期预警条（仅在有临期物品时显示） |   <- M2 接入后自动出现，点击直达物品页
|                                   |
|  ┌─────────────────────────────┐  |
|  │ 体重趋势（最近 30 天折线图）  │  |   <- 最新体重 + 涨跌差值 + fl_chart 曲线
|  └─────────────────────────────┘  |
|  ┌─────────────────────────────┐  |
|  │ 今日习惯打卡（Streak 风格）   │  |   <- 一键勾选 + 连续天数 + 迷你热力图
|  └─────────────────────────────┘  |
|  ┌─────────────────────────────┐  |
|  │ 今日饮食（早 / 午 / 晚 / 加餐）│  |   <- 极简时间线 + 缩略图
|  └─────────────────────────────┘  |
+-----------------------------------+
|  [身体]    [物品]    [工具]   [设置] |   <- 底部 4 Tab（桌面宽屏切左侧栏）
+-----------------------------------+
```

---

## 6. 分期里程碑规格（M1 → M4）

### M1：高颜值外壳 + 身体管理（`features/body`）
1. **视觉与主题底座**：
   - 支持浅色 / 深色 / 跟随系统，支持自定义强调色（默认克莱因蓝或用户可选色板）。
   - 统一圆角卡片 + 1px 淡描边 + `lucide_icons_flutter` 图标。
2. **体重管理（`WeightEntry`）**：
   - 字段：`id`, `recordedAt` (DateTime), `weightKg` (double), `note` (String?), `updatedAt`, `deletedAt`。
   - 功能：新增/编辑/删除体重记录；展示最新体重、较上次变化；`fl_chart` 平滑折线图，支持切换时间范围（7 天 / 30 天 / 90 天 / 全部）。
3. **极简饮食记录（`MealEntry`）**：
   - 字段：`id`, `eatenAt` (DateTime), `mealType` (`breakfast | lunch | dinner | snack`), `note` (String), `imageLocalPath` (String?), `imageRemoteKey` (String?), `updatedAt`, `deletedAt`。
   - 功能：底部弹窗 5 秒快速录入（选餐次 + 输入文字 + 可选从相册选图或拍照）；按日期分组回看。
4. **习惯打卡（`Habit`）**：
   - 字段：`id`, `name`, `icon`, `colorValue`, `completions` (`Map<String, CompletionRecord>`，key 为 `YYYY-MM-DD`，value 为 `{done: bool, updatedAt: int}` UTC 毫秒时间戳 — *[架构决策]* 从 M1 起记录单日时间戳，确保多端并发打卡与取消打卡在 M4 同步时互不覆盖且零数据迁移), `createdAt`, `updatedAt`, `deletedAt`。
   - 功能：新增/编辑/归档习惯；一键打卡/取消；自动计算当前连续天数（Current Streak）与最长连续天数；展示近期打卡热力格子。

### M2：物品管理 + 本地通知（`features/items` + `services/notification_service.dart`）
1. **统一物品模型（`TrackedItem`）**：
   - 字段：`id`, `name`, `category` (`electronics | medicine`), `startDate` (DateTime?, 购买/生产日), `expiryDate` (DateTime, 过保/过期日), `remindDaysBefore` (int, 默认电子产品 30 天、药品 30 天，可自定义), `note` (String?), `archived` (bool), `updatedAt`, `deletedAt`。
   - 视图与筛选：支持「全部 / 电子过保 / 药品临期」切换；按剩余天数升序排列；区分 **已过期（红） / 临期（橙） / 安全（灰/绿）** 状态徽章。
   - 首页联动：存在临期或已过期未归档物品时，在「身体/今日」页顶部展示轻量化预警横幅。
2. **本地系统通知**：
   - 使用 `flutter_local_notifications` + `timezone`。
   - 在物品新增、修改、删除、归档或 S3 同步拉取完成后，自动重算并调度对应 `expiryDate - remindDaysBefore` 当天上午（如 09:00）的本地提醒通知。
   - 在 Android 上正确申请通知权限；在 Windows 上优雅降级（不阻塞运行，应用内预警照常显示）。

### M3：纯查看器工具箱（`features/tools`）
1. **双重打开入口（纯查看，不管理文档库）**：
   - **App 内选择**：工具页提供「打开 Markdown 文件」和「打开 PDF 文件」两个入口，通过 `file_picker` 选择设备本地文件直接查看（不建文档库、不纳入 S3 同步；Android 上为避免系统沙盒产生冗余副本，不强制保留永久“最近文件”路径）。
   - **系统级「用 DailyHub 打开」**：
     - **Android**：在 `AndroidManifest.xml` 中为 `.md`（`text/markdown`、`text/plain` 过滤 `.md`）与 `.pdf`（`application/pdf`）配置 `ACTION_VIEW` Intent Filter，通过原生桥接读取 `content://` URI 内容流直接送入对应查看器（冷启动与热唤醒均支持）。
     - **Windows**：在 `main(List<String> args)` 中解析命令行传入的本地文件路径参数，若为 `.md` 或 `.pdf` 则直接路由进入对应查看器。
2. **Markdown 查看器**：
   - 渲染常见 Markdown 语法（标题、列表、任务复选框、代码块、引用、表格、网络/本地图片），配色自动适配 App 当前深浅主题，支持字号调节。
3. **PDF 查看器（支持目录 TOC）**：
   - 使用 `pdfrx`（同时原生支持 Android 与 Windows，且支持读取 PDF Outline 目录树）。
   - 支持双指/滚轮缩放、页码指示器、右上角目录按钮弹出 **嵌套章节目录树**，点击任意章节立即跳转到对应页码；若 PDF 本身无目录，则给出温和提示并提供页码快速跳转。

### M4：S3 跨端同步（`services/s3_sync_service.dart`）
1. **配置项（存在本地设置 Box，永不上传）**：
   - `endpoint`（如 `https://<account>.r2.cloudflarestorage.com`）、`region`（如 `auto` / `us-east-1`）、`bucket`、`accessKeyId`、`secretAccessKey`、`prefix`（默认 `daily_hub/`）。
   - 提供「测试连接」、「立即同步」按钮，以及上次同步时间与结果状态提示。
2. **同步触发策略**：
   - **启动自动同步**：已配置有效 S3 凭证时，App 启动完成初始化后自动异步执行一次同步（不阻塞首屏渲染）。
   - **可配置定时同步**：设置页支持开启/关闭定时同步及选择间隔（如关闭 / 每 15 分钟 / 每 30 分钟 / 每 1 小时 / 每 6 小时）；App 前台运行期间由定时器触发，Android 端可选接入系统定时任务（`workmanager`）在后台按周期执行。
   - **并发与安全保护**：同步器内置互斥锁（in-flight lock），防止启动同步、定时同步与手动点击重叠；离线或网络异常时静默记录状态并在下次重试，不弹窗打断日常使用。
3. **同步协议（安全合并，防覆盖）**：
   - 采用纯 Dart 实现 AWS Signature V4 请求（`PUT` / `GET` / `HEAD`），零原生平台差异。
   - 同步流程固定为 **Pull → Merge → Push**：
     1. 从 S3 拉取 `daily_hub/snapshot.json`（若不存在则视为空远端）。
     2. 按实体 `id` 逐条执行 **Last-Write-Wins（LWW）合并**：比较 `updatedAt`（UTC 毫秒时间戳），取较新版本；删除操作以 `deletedAt` 软删除墓碑传播，避免删掉的数据复活。
     3. 习惯打卡记录 `completions` 按日期维度逐日比较 `CompletionRecord.updatedAt` 取较新值，既支持多端同日/异日并发打卡，也支持取消误打卡跨端生效。
     4. 将合并后的最新快照写回本地 Hive 并刷新内存中的 Controller 状态，再上传回 S3。
   - **饮食图片同步**：仅对有 `imageLocalPath` 且尚未上传的图片，按 `daily_hub/media/<mealId>.jpg` 增量上传；拉取到仅有 `imageRemoteKey` 的饮食记录时按需下载并缓存到本地。

---

## 7. 交由实现阶段自行决定的细节（Left to Builder）

- 具体的 Hive Box 名称、路由过渡动画时长、卡片具体圆角/字号像素值。
- 体重图表的空状态占位文案、通知渠道 ID（Android Notification Channel ID）与默认提醒时间点微调。
- Markdown 渲染具体选用的 Dart 包（如 `flutter_markdown_plus` 或 `markdown_widget`，以兼容 Flutter 3.50 为准）。
- 单元测试与 Widget 测试的组织方式。
