# DailyHub v2.0（Streak 个人定制版第二阶段）设计文档

- **日期**：2026-12-26
- **基线分支**：`feat/dailyhub-streak` → 新分支 `feat/dailyhub-v2`
- **视觉原则**：继续 100% 沿用 Streak Classic 视觉、动效与 Glance 小组件质感。

---

## 1. 目标与范围（Goals & Non-Goals）

### 本轮 6 大目标
1. **接入 S3 云端多端同步（腾讯云 COS 优先适配 + 含饮食图片去重同步）**
   - 自研纯 Dart AWS SigV4 客户端，原生支持 **腾讯云 COS**（提供快捷预设：填 `Bucket` 与 `Region` 如 `ap-shanghai` 自动拼 `https://<bucket>.cos.<region>.myqcloud.com`，同时支持自定义 Endpoint & Path-Style 兼容 Cloudflare R2 / 阿里云 OSS / MinIO / AWS S3）。
   - 同步数据：`habits`（含打卡完成度）、`categories`、`focus`、`weights`、`meals`（含热量与内容哈希去重照片 `media/meals/<sha256>.jpg`）、`items`（含软删除墓碑）。
   - **不同步**：本地 Markdown 待办文件；S3 密钥仅存本机，绝不写入云端或 `.zip` 备份。
   - 触发机制：**打开 App 自动同步一次** + **定时同步（关 / 15 / 30 / 60 分钟）** + **数据变更后 5 秒防抖静默上传** + **【设置 → 数据】顶部手动立即同步与测试连接**。
   - Android `AndroidManifest.xml` 补齐 `INTERNET` 权限。
2. **饮食热量（kcal）与分餐体验升级**
   - `MealEntry` 新增 `calories`（`int?`，单位 `kcal`，兼容旧数据）。
   - 新增可选 **每日热量参考目标**（存 `LocalStore` setting `dailyCalorieGoal`，默认 `0` 表示未设置；设置后在【今天】饮食卡片、饮食详情页与桌面小组件展示 `已摄入 / 目标 kcal` 进度条）。
   - 饮食详情页按天内 **早餐 / 午餐 / 晚餐 / 加餐** 分组展示每餐与当日总热量，支持 **点击缩略图放大全图预览**（带 `InteractiveViewer` 缩放）。
   - 【统计 → 饮食】新增 **今日/日均热量、分餐次热量分布（`HabitDonut`）与每日热量趋势图**。
3. **PDF / Markdown 查看器增强（保持纯查看器，不做文档库）**
   - 记住最近打开的 **6 个文档**（点击【今天】顶栏文档图标弹出轻弹层：顶部「选择本地文件」+ 下方最近阅读续读列表，支持清空）。
   - 自动记住 **PDF 上次阅读页码**（打开同一 PDF 自动恢复页码）与 **Markdown 偏好字号**。
   - **PDF 夜间护眼反色模式**：顶栏月亮按钮 **纯手动开关**（默认关闭，绝不自动切换）。
   - 点击 PDF 顶栏 `第 X / Y 页` 弹出页码直达输入弹窗（带 `1..pageCount` 边界校验）。
4. **设置与功能彻底瘦身**
   - **删除 MyRoom 全部相关入口与元素**：统计页去掉 `RoomEntry`、偏好设置去掉游戏化 Beta 开关、今日页打卡去掉 `CoinBurst` 金币动画。
   - **删去 Express 风格**：【应用风格】仅留 Classic（默认）与 Minimal；旧配置若为 `appStyle == 2` 自动回落到 `0`（Classic）。
   - **删去桌面灵动岛（Desk Island）**：移除偏好设置中的 Desk Island 开关，Windows 启动不再拉起隐藏的 `STREAK_ISLAND` 窗口（同时彻底消除任务栏/窗口标题残留 `Streak` 的问题；保留 Windows 最小化到托盘与开机自启）。
   - **删去【支持】卡片、偏好设置「笔记」开关（及习惯长按「添加笔记」）、【数据】页顶部「从其他应用导入」卡片**。
5. **安卓桌面小组件体系（全量沿用 Streak Glance 视觉与样式配置）**
   - 原版习惯/今日/热力图/统计/专注小组件保留，桌面显示名统一为 `DailyHub · xxx`。
   - **改造 `TodosWidget` → `DailyHub 随记`**：对接 Markdown 待办列表（支持 **方案 2：桌面直接点勾选，乐观刷新 Glance 并在后台安全读写 SAF `.md` 文件**），底部附加临期预警摘要条，右上角 `+` 直达新建待办。
   - **新增 `DailyOverviewWidget` → `DailyHub 日常总览`**：`2×2` / `4×2` 自适应布局，展示 **最新体重 + 涨跌、今日饮食热量 / 热量目标进度条、最近 2~3 件过期/临期物品**。
   - **新增 `ItemExpiryWidget` → `DailyHub 物品临期`**：独立临期与过保预警清单小组件（按紧急度红/橙/绿展示最近 4~5 件物品，点击直达【随记】）。
6. **一轮细节小修**
   - 清理 Windows 残留 `Streak` 字样；
   - 修正体重/饮食统计年份口径（年度最新体重、所选年份内最长/当前连续天数）与物品 12 月柱状图 Y 轴刻度自适应防拥挤；
   - 备份合并导入按 `updatedAt` 合并新旧体重/饮食/物品记录；
   - Android SAF 持久化写权限不足时提示用户；Markdown 链接点击异常捕获。
