# DailyHub M3（纯查看器工具箱：Markdown 与带目录 PDF 查看器 + 系统打开）实施计划

> **执行规范**：按任务顺序使用 `superpowers:executing-plans` 与 `superpowers:test-driven-development` 在分支 `m3-document-viewers` 上逐项落实，每项先写失败测试再实现并提交。

**目标**：在已合入 `main` 的 M2 基础上交付 M3「随手工具」纯查看器模块：支持 App 内选文件与系统级「用 DailyHub 打开」（Android Intent + Windows 命令行参数）两种方式打开 `.md`（深浅主题自适应 + 字号调节）与 `.pdf`（缩放、页码与嵌套目录 TOC 一键跳转）。

**架构**：坚持“只做纯查看器、不管理文档库、不纳入 S3 同步”原则。通过 `OpenedDocument` 统一封装本地路径/内存字节输入，`ExternalFileService` 桥接 Windows `args` 与 Android `MethodChannel('daily_hub/open_file')`，`ToolsPage` 提供 `file_picker` 入口，`MarkdownViewerPage` 与 `PdfViewerPage` 独立渲染。

**对应设计文档**：`E:\Project\Android Project\First\docs\superpowers\specs\2026-12-25-daily-hub-design.md`

## 全局约束

- 纯查看器边界：不建文档库文件夹、不持久化复制用户文档到业务库、不纳入 S3 同步。
- Android 支持 `ACTION_VIEW` Intent（冷启动与 `onNewIntent` 热唤醒），Windows 支持 `main(List<String> args)` 文件路径参数。
- UI 延续 Streak 质感（`HubCard`、`HubMotion`、`AppTokens`、品牌紫 `#7C3AED`）。

## 重点审查风险（Review Focus）

- **非法/不支持的文件后缀或不存在的启动路径**：命令行或系统传入非 `.md`/`.pdf` 文件、空路径或不存在文件时，必须静默忽略或温和提示，绝不崩溃。*（由任务 1 测试守卫）*
- **无目录（Outline）PDF 与越界页码输入**：当 PDF 没有目录大纲时，`PdfOutlineSheet` 必须展示友好提示并允许输入页码跳转，同时拦截 `<= 0` 或 `> pageCount` 的非法页码。*（由任务 3 测试守卫）*
- **超大/损坏 Markdown 或非 UTF-8 文本**：读取 `.md` 文件失败或含非法字节时需容错解码（`allowMalformed: true`）并显示错误提示而非白屏。*（由任务 2 测试守卫）*
- **冷启动与热唤醒打开外部文件**：`DailyHubApp` 挂载全局 `navigatorKey`，确保外部传入文档时安全推入查看页而不丢失主导航栈。*（由任务 4 测试守卫）*

---

### 任务 1：文档依赖接入、`OpenedDocument` 与跨端外部打开服务

**涉及文件**：
- 修改：`pubspec.yaml`（添加 `file_picker`、`flutter_markdown_plus`、`pdfrx`）
- 修改：`android/app/src/main/AndroidManifest.xml`、`android/app/src/main/kotlin/com/yangzhiyu/daily_hub/MainActivity.kt`
- 创建：`lib/features/tools/data/opened_document.dart`、`lib/services/external_file_service.dart`
- 测试：`test/services/external_file_service_test.dart`

- [ ] **步骤 1**：编写失败测试，覆盖 `.md`/`.markdown`/`.pdf` 大小写后缀识别、不支持后缀返回 `null`、Windows `args` 解析有效与不存在路径。
- [ ] **步骤 2**：运行测试确认失败（RED）。
- [ ] **步骤 3**：配置依赖、实现 `OpenedDocument`、`ExternalFileService` 以及 Android `ACTION_VIEW` Intent Filter 与 `MainActivity.kt` 桥接。
- [ ] **步骤 4**：运行测试确认通过（GREEN）并提交。

---

### 任务 2：Markdown 主题自适应查看器（`MarkdownViewerPage`）

**涉及文件**：
- 创建：`lib/features/tools/pages/markdown_viewer_page.dart`
- 测试：`test/features/tools/markdown_viewer_page_test.dart`

- [ ] **步骤 1**：编写失败 Widget 测试，验证标题/正文/代码块渲染、点击字号增大/减小按钮实时调整字号、空/错误内容优雅降级。
- [ ] **步骤 2**：运行测试确认失败（RED）。
- [ ] **步骤 3**：实现 `MarkdownViewerPage`（适配浅色/深色 `AppTokens`、代码块圆角容器、字号 13~22px 调节、`allowMalformed: true` 容错解码）。
- [ ] **步骤 4**：运行测试确认通过（GREEN）并提交。

---

### 任务 3：PDF 查看器与嵌套目录树（`PdfViewerPage` + `PdfOutlineSheet`）

**涉及文件**：
- 创建：`lib/features/tools/widgets/pdf_outline_sheet.dart`
- 创建：`lib/features/tools/pages/pdf_viewer_page.dart`
- 测试：`test/features/tools/pdf_outline_sheet_test.dart`

- [ ] **步骤 1**：编写失败测试，覆盖多级目录树缩进展示与点击章节回调、无目录时的温和提示与页码快速跳转校验（合法页码跳转、越界页码拦截）。
- [ ] **步骤 2**：运行测试确认失败（RED）。
- [ ] **步骤 3**：实现 `PdfOutlineSheet`（支持任意嵌套层级目录项与页码跳转）与基于 `pdfrx` 的 `PdfViewerPage`（缩放、页码显示、右上角目录按钮、`goToDest` 跳转）。
- [ ] **步骤 4**：运行测试确认通过（GREEN）并提交。

---

### 任务 4：工具页入口、全局接线、全量验证与分支总审查

**涉及文件**：
- 创建：`lib/features/tools/pages/tools_page.dart`
- 修改：`lib/app/home_shell.dart`、`lib/app/daily_hub_app.dart`、`lib/main.dart`、`test/widget_test.dart`

- [ ] **步骤 1**：更新 `test/widget_test.dart`，验证切换到「工具」Tab 展示真实 `ToolsPage`（Markdown 与 PDF 双入口卡片）。
- [ ] **步骤 2**：运行测试确认失败（RED）。
- [ ] **步骤 3**：实现 `ToolsPage`、替换 `HomeShell` 的 M3 占位页、在 `main(List<String> args)` 与 `DailyHubApp` 接入 `ExternalFileService` 自动路由打开外部文档。
- [ ] **步骤 4**：运行全量 `flutter analyze`、`flutter test` 与 Windows 编译验证，提交后派发独立总审查代理验收。
