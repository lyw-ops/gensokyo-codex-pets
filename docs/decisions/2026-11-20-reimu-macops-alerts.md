# 2026-11-20 · 灵梦接管 MacOps 的提醒，加状态面板（1.53 / build 55）

来源：MacOps 会话（「MacBook 管理项目」）转来用户的要求——「这个项目里的所有功能都可以往灵梦桌宠里面塞，让他通知我」，
桌宠部分交给本对话。MacOps（`~/Documents/MacOps`）每 5 分钟由 launchd `local.macops.watchdog` 写 `~/.local/share/macops/state/`。
桌宠只读这些文件，不改 MacOps 的任何东西。

## 读事件

- `events.jsonl`（每行 `{id, time, source, kind, level, title, text, ref}`）：工作计时器每秒一拍，每 5 秒看一次大小和修改时间，变了才读；
  只读最后 256 KB，尾部第一行半截丢弃，不是事件的行跳过。文件或目录不存在就是空的。
- 已读位置存在偏好 `macopsLastID` / `macopsLastTime`（最新看到的那一条，不管说没说）。下次从这个 id 之后算新事件；
  id 已不在尾部时按 `time` 取更晚的；第一次运行（没有位置）只把 12 小时内的事件当新的。重启不重复。
- `level` 通用处理（info / warn / critical，不认识的算 info）；不认识的 `kind` 用通用台词。
- 显示器睡眠（`suspended`）或开关关着时，新事件留着，下次能说时一起说。

## 她怎么说

`PetBehavior.alert(_:level:now:)`，不受「工作状态变化时说一句」开关管（那是工作台词）：

- info：一句短话，5 秒，不换画面。
- warn / critical：8 秒。站着闲着时举御币（`react_gohei`），台词在御币收起后继续留着；坐着吃饭、喝茶、托腮时不换画面，只喊；夜里睡着会被叫醒（info 不叫醒）。
- 台词（`PetLines.macops`，info / warn / critical）：
  - quota：额度用了不少了 / 额度快用完了！ / 额度见底了！
  - disk：磁盘有点挤了 / 磁盘快满了！ / 磁盘要满了！快！
  - session_over：有对话该换了 / 该换个对话框了 / 对话撑不住了！
  - session_emergency（MacOps 会话后来补的：对话还在跑，单次任务已过 85% 急停线）：对话快撑满了 / 这步做完就收尾！ / 对话要爆了！
  - 其他：有条新消息 / 有事要你看看 / 出事了！快看！
- 同一批多条合成一句：「攒了N条提醒」「N条提醒，有急的！」，十条以上「攒了好多提醒！」「好多提醒，有急的！」。
- 日志：`macops`（新事件数、最高 level、kinds、是否首次运行）、`macops_alert`（level、台词、怎么显示的）、`macops_panel`。

## 看详情

- 提醒后 30 秒内点她，打开「MacOps 状态」面板，不算戳她；过了 30 秒点她照常互动。
- 右键菜单顶层「MacOps 状态…」（有未读时带条数）；菜单栏标题加 `⚠︎N`；「行为」里开关「MacOps 提醒时说一声」（`noMacOps`，默认开，关掉后只在面板里看）。
- 面板（`MacOpsPanelController`，浮动小窗，可选中文字）显示 `summary.json`：两个额度（≥80% 橙、≥95% 红）、磁盘空闲与已用比例、
  各项目大脑上下文、各项目 Claude/Codex 会话数、超线数、最高%、超线对话（按 % 排前 15 个）、最近 12 条事件（未读带 ●）；没有数据时写明。
  打开后未读清零。`sessions.json` 暂不用。
- `--macops-root DIR` 可指向别的状态目录（测试用）。

## 文件

- 新增 `desktop/macos/MacOps.swift`；改 `PetBehavior.swift`、`main.swift`、`build.py`（编进 MacOps.swift，版本 1.53 / 55）、`test_behavior.swift`。
- 右键菜单顶层多了一项，自检里「顶层一行状态、三个动作」改成「四个动作」，行数上限 9 → 10。

## 验证

- 行为 494 项（新增 5 项：站着举御币且台词留住、吃饭时不换画面、info 不受工作台词开关影响、warn 叫醒 info 不叫醒、台词长度和合并句）。
- 原生 72 项（新增 MacOps 一项：文件不存在、变化检测、按 id 再按时间取新事件、首次 12 小时窗口、坏行、1 MB 以上只读尾部、合并台词、面板内容、提醒后单击开面板而过后不开）。
  `--qa-report` 时用 `--macops-root` 的数据渲染面板图，见 `build/reimu-macops-v1/macops-panel-review.png`（真实数据的副本）。
- 27 个资源包测试通过；其中 `test_rebattle.py` 被 iCloud 移到云端读不到，用从 `test_execution.py` 反推的等价副本跑，通过。
- 端到端（预览身份副本 + 状态目录的临时副本 + 单独日志，没有写正式文件，日志存 `build/reimu-macops-v1/e2e-behavior.jsonl`）：
  首次运行报出真实的 Codex 94%；追加 disk warn + quota critical 合成「2条提醒，有急的！」；未知 kind（cleanup_report, info）说「有条新消息」；
  session_emergency 说「这步做完就收尾！」；重启不重复；删掉 events.jsonl、目录不存在都不崩；4.5 MB 事件流只读尾部，1165 条新事件合成「攒了好多提醒！」。
- 没测到：真屏幕上用鼠标点开面板。

## 安装

用户「可以，安装」。在已安装 1.52 的程序包上换程序本体、改版本号后签名。回退包 `build/reimu-1.53-install-20261120/rollback-1.52-build54.zip`（`f57ced45…`），
解包后与被替换的 1.52 逐文件一致。18:07 安装，启动日志 1.53 / build 55；正式运行立即读了真实的 events.jsonl，首次运行说「额度快用完了！」（Codex 每周 94%），
已读位置存为 `1795167420651755000-quota`。已告诉 MacOps 会话可以把 `config/watchdog.json` 的 `notify` 设为 false。

## 未提交

仓库有 1406 个文件被 iCloud 移到云端（含 182 MB 的 git 数据包，`dataless`），git 和仓库门禁读它们时卡住，这次改动在工作区里还没提交。
停掉卡住的 git 进程、让 iCloud 下载被拦下了，要用户在访达里对仓库「立即下载」或把仓库移出 iCloud。

## 1.54 / build 56：面板重做（18:38 安装，用户「可以，安装」）

用户问「窗口 UI 是否能够优化？字体是否能够优化？」。原面板是一个文本框里的纯文字，大小一样、长标题折行、额度看不出满没满。

- 换成 SwiftUI 卡片（`MacOpsPanelView`，放在 `NSHostingView` 里）：半透明毛玻璃窗口（`NSVisualEffectView` popover 材质，标题栏透明，可拖背景移动，默认 400×600、最小 340×320，内容多时滚动）。
- 卡片：额度、磁盘、项目大脑、项目会话、超线对话（前 10 个，标题单行省略，下面一行工具 · 项目 · 线）、最近提醒（警告/紧急图标，未读加粗带蓝点）。
- 额度、磁盘、项目大脑都配颜色条：绿 / 橙 / 红（额度 80 / 95，磁盘已用 85 / 95，大脑 40 / 50）。磁盘写「空闲 410.5 GiB · 共 926 GiB」，右边「已用 56%」。
- 字体：标题和数字用系统圆体（中文为苹方），数字等宽对齐；层级 20 / 13 / 11，次要信息灰色。
- 面板内容先算成 `MacOpsPanelModel`（纯数据，自检检查它），再画。审阅图用 `ImageRenderer` 离线渲染浅色、深色两张（`build/reimu-macops-v1/macops-panel-v2-light.png`、`-dark.png`）；
  离线渲染器画不出 ScrollView 里的内容，所以审阅图用不滚动的版本、纯色背景。
- 原生 72 项、行为 494 项、27 个资源包测试（rebattle 用等价副本）通过。回退包 `build/reimu-1.54-install-20261120/rollback-1.53-build55.zip`（`de74f244…`）。
- 1.53 运行期间（18:13）已经真实提醒过一次：session_over（warn）说「该换个对话框了」。1.54 启动后没有重复。
- 真实窗口（毛玻璃、滚动）没有在屏幕上看过。仍未提交（iCloud）。

发布：提交 [2d93168](https://github.com/lyw-ops/gensokyo-codex-pets/commit/2d93168b8c79d5f285e641ba00884ff3328d41af) 已推送到 origin/main（1.53、1.54、1.55 合在这一个提交里，因为三版改的是同一批文件）；没有打标签。
提交前仓库门禁和观察器测试通过。git 恢复的经过见 `HANDOFF.md` 2026-11-20 19:15。
