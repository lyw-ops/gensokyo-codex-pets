# 2026-11-11 · 桌宠的记录、台账和本地工具包从 Sprite Harness 仓库分出来

用户说「我认为我们的repo得清理一下，harness跟桌宠分开」。我清点后给了方案，用户回复「按方案拆」。

## 拆之前

Sprite Harness 仓库本该只放通用工具，但它的 49 份决策记录里 47 份、32 个台账任务里 30 个、2824 行交接文档的大部分、
以及本地不进 Git 的 `build/`（4.9 GB、114 个目录）里的 101 个目录，都是这个桌宠的。

## 做了什么

| 内容 | 现在的位置 | 怎么搬的 |
| --- | --- | --- |
| 47 份灵梦决策记录 | 本仓库 `docs/decisions/` | 从 Harness `3a21a15` 原样复制，文件名和内容不变；Harness 那边删除 |
| 30 个 `REIMU-*` 台账任务 | 本仓库 `workflow/tasks.json` 及生成的三个视图 | 任务内容不变；生成器 `update.py` 复制了一份（只用标准库） |
| Harness 交接文档 | 本仓库 `docs/handoff-archive-from-harness.md`（搬出前的完整内容） | Harness 那边只保留和工具有关的 20 节 |
| 101 个本地目录（工具包、对照图、回退包） | 本仓库 `build/`（不进 Git） | 同一磁盘内改名移动；清单在 `build/MOVED-FROM-HARNESS.txt` |

- **没有改写历史。** 本仓库一次提交搬入（`dc53300`），Harness 一次提交搬出（`9d93b5b`）；搬走的东西在 Harness 的 `3a21a15` 里仍然看得到。
- **唯一的跨仓库依赖**是 `REIMU-ACTIONS-001` → `HARNESS-KEYFRAMES-001`（已完成）。台账生成器不认识另一个仓库的任务，所以改成了一条指向 Harness 台账的证据链接。
- **仓库门禁**新增一步：`python3 workflow/update.py --check`。
- **Harness 那边**：台账只剩两个 `HARNESS-*` 任务；`tests/test_workflow.py` 原来拿一个灵梦任务当样本，改用 Harness 的任务；测试和 `scripts/verify.py` 通过。
  `examples/` 下两个灵梦示例是工具的演示数据，留在那边。

## 仍然依赖 Harness 的地方

构建和素材校验要用 Sprite Harness 的 Python 环境（Pillow 和 `sprite-harness` 命令）。本机在本仓库根目录放了一个不进 Git 的符号链接
`.venv → ../Spirite harness/.venv`（写在 `.git/info/exclude` 里），这样工具包里的 `../../.venv/bin/python` 搬过来后照样成立。换一台机器要自己建这个链接或环境。

## 验证

- 搬完后从新位置重跑了垂头工具包的完整流程（接收、Harness 校验、像素门），并重新导出了垂头、坐下、夜间睡眠、哈欠、烟雾、收工茶六个资源包：
  清单摘要与 `build.py` 里钉的完全一致。收工茶的导出脚本会把 README 写回确认前的版本，我用 Git 恢复了它。
- 本仓库门禁、362 项行为测试通过；工作区干净。已安装的应用不读这些目录，运行不受影响。
- 查过 `~/.claude/settings.json`、`~/.codex` 配置和 `~/Library/LaunchAgents`：没有钩子或常驻任务指向被搬走的目录。

## 没做的和要知道的

- 9 月的旧工具包（约 70 个脚本里有相对路径）是按档案搬过来的，我没有逐个重跑；其中凡是假定「上两级是 Harness 仓库根目录」去读 Harness 源码或示例的，现在会找不到。
- 旧记录正文里写的「Harness `build/…`」「Harness `docs/decisions/…`」没有逐句改，含义见 `docs/decisions/README.md` 和 `HANDOFF.md` 顶部的说明。
- 两个仓库都还在被同步的 `~/Documents` 里，冲突副本的成因没有消除；移出去是另一件事，用户还没决定。
