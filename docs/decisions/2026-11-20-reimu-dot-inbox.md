# 2026-11-20 · Dot 的话也让灵梦转告：用户确认，随 1.55 / build 57 安装

用户：「我们是否能给 codex 的 dot 的消息也放到这个 pet 里面」，听完做法后说「做吧」。

## 先查到的事实

Dot 是 Codex 应用里那个常驻的云端助手（应用内部叫 aeon；用户的这个显示名是「博丽灵梦」）。在这台 Mac 上能找到的只有：

- `~/.codex/.codex-global-state.json` 里每个 Dot 对话的最后活动时间（`aeon-last-activity-v1:<id>`）、外观、未读列表；**没有消息正文**。
- 本机线程库 `state_5.sqlite`、摘要库里都没有 Dot 的对话；Dot 的消息走 `aeonMessaging`，存在云端。
- 本机挂着一个 `codex exec-server --remote …`，也就是这台 Mac 登记成了云端可以远程执行命令的环境。

所以桌宠没有办法「读」Dot 的消息。不走的两条路：拿用户的 ChatGPT 登录凭据去调私有接口；读系统通知数据库（要全盘访问权限）。
只提示「Dot 有新动静」（读上面那个状态文件）也做得到，但没有正文，而且依赖应用的内部文件；用户选的是带正文的做法。

## 做法：Dot 自己把话留下，灵梦转告

- **写入**：`ReimuPet --dot-say 正文 [--dot-title 标题] [--dot-level info|warn|critical]`，正文给 `-` 时从标准输入读。
  这是桌宠自己的可执行文件的一个命令行模式：往 `~/.local/share/reimu-pet/dot/events.jsonl` 追加一行 JSON 就退出，不开窗口。
  一条消息一行（一次 `write`，`O_APPEND`），格式和 MacOps 的事件相同（`id` `time` `source: dot` `kind: message` `level` `title` `text`）。
  正文截到 4000 字、标题截到 60 字并压成一行；空消息拒绝（退出码 1）。文件权限 0600。
- **读取**：运行中的桌宠每两秒看一次这个文件，变了才读（复用 `MacOpsFeed`：尾部 256 KB、按 id 记已读位置，退而按时间；第一次运行只算 12 小时内的）。
  已读位置存在偏好 `dotLastID` / `dotLastTime`，重启不会重说。
- **说**：她只用自己的话通报，不念 Dot 的原文：「Dot捎话来了」／「Dot有事找你」（warn）／「Dot说有急事！」（critical）；
  几条一起来合成一句「Dot留了3条话」「3条话，有急的！」，十条以上「Dot留了一堆话」。走 `PetBehavior.alert(… source: "dot")`，和 MacOps 的提醒同一套规则：
  不换场景；站着没事时 warn 以上举御币；warn 以上能把夜里睡着的她叫醒，普通消息不叫。日志名是 `dot_alert`。
- **看**：通报后 30 秒内点她，打开「Dot 的话」面板（最近 30 条，新的在上，全文可选中复制，未读带蓝点）；MacOps 和 Dot 都刚说过话时，点她打开后说的那个。
  平时在右键「更多 › Dot 的话…」；有未读时顶层也多一行，菜单栏标题多一个 `✉︎N`。
- **开关**：「行为 › Dot 捎话时说一声」（偏好 `noDot`，默认开）。关掉后不说，面板和未读数照旧。
- **互不抢话**：MacOps 和 Dot 的通报互相让 8 秒，不会一个气泡盖掉另一个。
- **隐私**：行为日志只记条数、级别、字数（`dot` / `dot_alert` / `dot_panel`），不记正文。正文只在那个收件箱文件里。

给 Dot 的指令文字在 `build/reimu-dot-inbox-v1/dot-instruction.md`，要用户自己贴进 Dot 的自定义指令。

## 改动

- 新文件 `desktop/macos/Dot.swift`：`DotInbox`（写入、合并台词）、`DotPanelModel`、`DotPanelView`、`MacOpsPanelController` 的 Dot 扩展。
- `PetBehavior.swift`：`PetLines.dot` / `dotBatch`，`alert()` 多一个 `source` 参数（默认 `macops`，原来的调用不变）。
- `main.swift`：`--dot-say` 命令行模式；`pollDot()`、`showDot()`、`toggleDot()`；单击分流；菜单三处；`--dot-root DIR`；一项原生自检。
- `build.py`：swiftc 现在是七个文件（多了 `Dot.swift`），版本 1.55 / build 57。`MacOps.swift` 没有改。
- 没有新图。

## 验证（候选构建，`build.py` 的 swiftc 行编进已装 1.54 的副本，只换可执行文件）

- 行为测试 497 项（新增 3 项）、原生自检 73 项（新增 1 项）、27 个资源包与状态测试通过；严格签名通过。
- 命令行：参数正文、标准输入（多行、引号、`$HOME` 原样）、空消息拒绝，各试一次，写出的两行 JSON 读回无误。
- 预览副本实跑（另一个 bundle id，临时收件箱，约 17 秒）：留言后 1 秒内读到并通报「Dot捎话来了」；随后两条（一条 critical）合成「2条话，有急的！」；
  日志里没有正文；已读位置写进了预览的偏好。摘录在 `build/reimu-dot-inbox-v1/review/preview-run.jsonl`。
- 面板审阅图 `build/reimu-dot-inbox-v1/review/dot-panel-light-dark.png`，是宿主自己渲染的，内容是编的三条示例，不是用户的真实消息。
- 没跑：仓库门禁和观察器测试（仓库的 git 数据包仍被 iCloud 卸载，门禁会卡住；观察器没有改动）。

## 已知不足

- **最关键的一环没验证**：Dot 能不能在这台 Mac 上执行这条命令、能不能写 `~/.local/share/`。要等用户把指令贴给 Dot、Dot 真留一次才知道。
- 留不留、留什么全看 Dot 照不照指令做；它漏了，灵梦就不知道。Mac 没开机或没连上时的消息不会补。
- 她不念原文，气泡里只有通报；全文要点开面板看。真实屏幕上的气泡和面板窗口没有人看过（面板图是离屏渲染）。
- 收件箱文件只增不减，没有清理；明文存在本机。任何本机程序都能往里写，她都会当成 Dot 的话通报（只是显示，不执行任何内容）。
- 5 句新台词没有送 Codex 审读。
- 1.53、1.54 和这一版都还没提交：仓库在 iCloud 的 `~/Documents` 里，git 数据包没下载到本机。

## 用户确认与安装（2026-11-20 18:54）

面板的浅色、深色审阅图发出后，我问「Dot 收件箱这版（1.55）可以安装吗？」，并说明 Dot 能否执行命令还没验证、她不念原文、
收件箱是只增不减的本机明文、台词没有送审、三个版本都还没提交；用户回复「可以，安装」。

- 安装的就是候选构建（源码在候选之后没有再改动）：与已装 1.54 相比只有可执行文件和 `Info.plist` 的版本号不同。
- 回退包 `build/reimu-1.55-install-20261120/rollback-1.54-build56.zip`（SHA-256 `e821152c…`），解包后与被替换的 1.54 逐文件一致、签名有效。
- 安装到 `~/Applications/灵梦桌宠.app`，与构建逐文件一致，严格签名通过；已安装的加载器 31 项 `reason` 全是 none；启动日志是 1.55 / build 57。
- **没有往真实收件箱里写测试消息**：不往真实桌宠里塞假事件的约定还在，所以已装版本的收件箱路径只由预览副本的实跑间接验证。
  真实收件箱目录现在还不存在，第一次有人执行 `--dot-say` 时才会建。
- 还没验证：Dot 真的留一次言（日志里出现 `dot` 和 `dot_alert`），以及真实屏幕上的气泡和面板。
- 未提交：git 数据包仍是 iCloud 的占位文件。

## 用户自己的第一条测试（2026-11-20 18:58）

用户在终端里运行了 `ReimuPet --dot-say "这是一条测试" --dot-title "测试"`，命令打印了编号。已装的 1.55 在 45 毫秒内读到并通报：
行为日志有 `dot`（new 1，info，6 字，first_run true）和 `dot_alert`（「Dot捎话来了」，shown remark）；收件箱目录和文件已建（0600），已读位置已存。
到我看日志时没有 `dot_panel`，也就是面板还没被真实的点击打开过。Dot 自己留言仍未发生。

发布：提交 [2d93168](https://github.com/lyw-ops/gensokyo-codex-pets/commit/2d93168b8c79d5f285e641ba00884ff3328d41af) 已推送到 origin/main（1.53、1.54、1.55 合在这一个提交里，因为三版改的是同一批文件）；没有打标签。
提交前仓库门禁和观察器测试通过。git 恢复的经过见 `HANDOFF.md` 2026-11-20 19:15。
