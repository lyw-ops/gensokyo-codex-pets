# 2026-11-12 干活时除了吃饭还做别的（1.48 / build 50）

## 起因

用户：「然后工作的时候除了吃饭我们还可以做一些别的动作」。此前干活时她只按任务数吃五种饭。

## 现在

1 到 3 项任务时（4 项以上她忙着吃，不做），进入干活 90 秒后每分钟掷一次，三成机会放下饭碗，在同一张矮桌上做 6 秒别的事，再回去吃；做过一次后至少隔 4 分钟。
进出属于新的姿态族 `desk`，显示桥的烟遮住切换（和每次换姿态族一样，点击、拖动、出错不等烟）。

| 动作 | 姿势表帧 | 台词 | 白天 / 夜里（23–7 点）权重 |
| --- | --- | --- | --- |
| `work_talisman` 写符 | 1↔2 每 0.4 秒交替 3.2 秒，再举符 2.8 秒（3） | 全程：「多写几张备着」「符不够用了」「这张能镇住吧」 | 0.45 / 0.2 |
| `work_coins` 数赛钱 | 4↔5 摇箱 2.4 秒，再捏一枚钱 3.6 秒（6） | 2.4 秒起：「…才这么点？」「赛钱箱又空了」「就这么几文…」 | 0.45 / 0.2 |
| `work_doze` 打瞌睡 | 打盹 2 秒（7），睡更沉 1.6 秒（8），惊醒 2.4 秒（9） | 先「呼……」，3.6 秒起：「没、没睡！」「我醒着呢！」「刚才谁说话？」 | 0.1 / 0.6 |

台词每组轮换，不消耗随机数。工作结束、图不可用、减弱动态都会立即结束它（`work_over` / `unavailable` / `reduced_motion`）；点击照常打断（优先级 34）。
关掉自主行为（`idleAutonomy`）时也不做。日志 `work_interlude` 带 `roll`、`p`、`picked`、`tier`、`night`，中了再带 `kind` 和 `pick`。
右键「行为」新开关「活少时偶尔写符、数赛钱、打盹」（偏好 `noInterludes`，默认开）。

## 画

- Codex（ChatGPT.app 自带的 CLI，image_generation）画了九张：三个动作的第一个姿势都改自已认可的收工茶图（去掉茶杯、茶壶和热气），第二、三个姿势改自各自的第一个姿势。第一批交付后 Codex 又清了一遍低 alpha 杂点重存（差异最多 4 级），用的是重存后的版本。
- `lock_poses.py`：每张只取相对它的来源图真正改动的地方（差异阈值 48、去斑、外扩 9 px、羽化 6 px），限定在关注区域内（写符、数赛钱 x 100–500、y 150–470；打瞌睡头会歪，包括整个蝴蝶结 x 60–540、y 15–470），第一个姿势再整块取桌面、手臂和脸（茶壶茶杯被去掉）以及左边原来热气的位置；其余像素逐字节等于来源图。重画在不同区域有不超过 1 px 的抖动（方向不一致，不是整体位移），容许并记录。
- 九张做成一个 11 帧姿势表 `eating/sources/work_interludes-v1`（0 和 10 = 姿势 1），`build.py --work-interlude` 钉 `4cf91c23…`。门槛：每帧等于锁定后的姿势，九个不同姿势，羽化边以外桌腿、草席、两侧等处和收工茶图 0 像素差异，减弱动态下全部帧等于第一帧。
- 工具包 `build/reimu-work-interludes-v1/`（`codex-run/`、`delivered/`、`lock_poses.py`、`interlude_intake.py`、`interlude_verify.py`、`export_package.py`、`build.sh`、`regions.json`），对照图在 `review/`。

## 接入

- `PetBehavior.swift`：`PetArtwork.workInterlude`、三个 `PetAction`（`interludes`）、各自的 `ActionSpec`、`PetLines.interlude` / `dozing`、`planInterlude`（在 `presentation` 里每次调用）、`PoseFamily.desk`、`interludeUnit` 可注入。
- `main.swift`：`WorkInterlude` 片段（`--work-interlude-root`）、`interludeAvailable/Enabled/Allowed`、菜单开关与素材损坏提示、`--validate-assets` 的 `interlude_*`、两项原生自检（片段与按时出现、开关）。
- 测试：行为 479 项（新增 6 项）、原生 69 项、26 个资源包与状态测试（新增 `test_work_interlude.py`）、观察器、仓库门禁、严格签名。

## 安装（2026-11-12 12:05）

用户看过对照动图（三段依次的 320 px 合成、宿主自己画的 160 px、九个姿势）后回复「可以，安装」。回退包 `build/reimu-1.48-install-20261112/rollback-1.47-build49.zip`（`9a72d379…`）解包后与 1.47 逐文件一致、签名有效；安装与构建逐文件一致，29 项素材 `reason` 全是 none，`interlude_frames` 11，启动日志 1.48 / build 50。

## 已知不足

- 10 句台词是我按人设写的，没送 Codex 审读。
- 打瞌睡第二张的鼻涕泡偏淡、盖住半张脸；摇赛钱箱两张差别小。
- 三成、一分半、四分钟、夜里六成都是初值。
- 动作内是静态姿势切换，不是逐帧动画。
- 发布：提交 [aa48fb6](https://github.com/lyw-ops/gensokyo-codex-pets/commit/aa48fb63e520874247ccfb99a196a69371b1e722) 已推送到 origin/main。

## 真实应用里的第一次（2026-11-12 12:06，1.48 / build 50）

安装重启后 12:05:07 进入干活（1 项，6 秒后 2 项），90 秒后 12:06:36.98 第一次掷：`roll` 0.002 对 `p` 0.300，中；`pick` 0.485 选中数赛钱（2 项档）。
同一刻 `bridge` 从 `work_eating_task_2` 到 `work_coins`（5 步烟），12:06:42.98 `action_end` `completed`（6.000 秒），再一次烟回到 `work_eating_task_2`。
这是从日志读到的，台词不进日志；屏幕上的样子以对照图为准。
