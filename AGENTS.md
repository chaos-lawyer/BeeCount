# Agent Instructions

## Localization

- When adding or changing source strings, update the corresponding Traditional Chinese entries (`app_zh_TW.arb`) in the same change.
- Add or change Korean (`app_ko.arb`) and Russian (`app_ru.arb`) translations only when the user explicitly asks.
- Default localization verification covers Simplified Chinese, Traditional Chinese, and English. Run Korean or Russian localization checks only when the user explicitly asks. This applies to automated tests, manual QA, and screenshots.
- These instructions apply to agent work. Follow the project's localization generator and fallback behavior for untranslated entries.

## Git Workflow

- 本自用仓库默认在本地 `main` 上开发、验证和提交，不自动推送。开始前核对当前分支、工作区和远端进度，保留其他人的改动，只提交本次任务文件。
- 只有用户明确要求推送或创建 PR 时，才推送授权范围内的提交。推送前核对待推送的全部提交，避免一并发布其他任务的改动。默认不开功能分支、不创建 PR。
- 提交到主分支不包含打标签、发版或生产部署。
- Commit messages must follow the project's Conventional Commits format and use Chinese for the subject and body.
- Pull request titles and descriptions must use Chinese. PR titles must follow the same Conventional Commits format as commit messages.
- Merge pull requests using **Squash Merge** (`method: "squash"` / `gh pr merge --squash`) by default to keep a clean single-commit linear history on `main`, unless the user explicitly asks to preserve individual commits.

## 验收收尾

- 每轮工作结束后默认直接清理本轮用完的临时构建、服务、专用模拟器和合成测试数据。先保存并校验独立报告，再按 `beecount-qa-cleanup` 核对归属、结束验收并回读结果。用户要求保留的环境、仍在使用的资源、真机数据和共享缓存要保留。

## Local Device Data

- Never run Flutter integration tests against the user's installed app package. Flutter uninstalls the application when integration tests finish, deleting its local data.
- Device integration tests must use a separate application ID or bundle ID, verified from the built artifact before installation. Otherwise use unit/widget tests and normal app runs.
- Preserve a private backup of the device database, preferences and attachments before any operation that can reinstall, clear or replace the app. Do not print credentials or commit backups.

## Local-First Architecture

BeeCount 是本地优先（Local-First）应用，UI 始终以本地 SQLite 与本地持久状态为第一事实源，远端变化通过同步引擎落本地后响应式驱动 UI。改动页面、Provider、云同步或数据库前，必须遵守 [Local-First 工程基准原则](docs/architecture/local-first-principles.md)：

- **禁止 Network-First 阻塞页面**：业务页面进入、切 Tab/账本或后台同步刷新时，不得用全屏 `CircularProgressIndicator` 等待网络返回；云端主导对象采用本地缓存优先 + 后台静默刷新（SWR），并在同步链路预热缓存。
- **写操作本地即时生效**：不得在本地保存路径或 SQLite `db.transaction()` 锁内发起网络请求（含 token refresh、能力探测、汇率拉取）；读取当前用户 ID 优先使用同步本地态（`cachedCurrentUser` / `currentUserId`）。
- **断网不丢状态、请求必有超时**：临时网络/5xx 故障不得清除本地持久化 session；所有 HTTP 请求必须设置明确超时。
- **零闪屏与防丢草稿**：高频本地 Provider 不滥用 `.autoDispose`，监听同步/刷新 tick 的 `AsyncValue.when` 默认加 `skipLoadingOnReload: true`，禁止在 `build()` 中反复新建 `Future`；高频 SQL 过滤与 JOIN 列需在 `_ensureQueryIndexes()` 补齐索引并避免 N+1 查询。

## Delivery Workflow

处理 BeeCount 项目开发任务时，先读取 [开发流程](.agents/skills/beecount-delivery/SKILL.md) 并按任务授权分流。用户指定单独阶段时从对应 Skill 开始。项目用户已授权明确提出的修改直接执行，实质 UI 改动可以跳过审稿确认。
社区维护任务按对象选用 [社区 Issue 分流](.agents/skills/beecount-issue-triage/SKILL.md) 或 [外部 PR 审查与收口](.agents/skills/beecount-external-pr/SKILL.md)。
