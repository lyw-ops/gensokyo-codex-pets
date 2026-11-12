# 2026-11-12 · 梦想封印「处决」：用户确认，随 1.51 / build 53 安装

用户：「多次点击生气的时候我们可以做一个处决动画，偶尔多次点击的时候概率触发」。

## 什么时候

- 站着时快速连点四下（每下间隔 0.5 秒内）本来是举御币（`react_gohei`）。现在这一下掷一次点：
  `PetBehavior.executionChance = 0.25`；距上一次被惹恼到第四下不到 180 秒（`executionAgainWithin`），用 `executionAgainChance = 0.6`。
  掷中就放 `react_execution`，没掷中照旧举御币。不随当天的签运变化（它不是好运的惊喜）。
- 「被惹恼」的时间每次第四下都记，坐着吃饭时的第四下也记；但处决本身只在站姿上放。坐在矮桌前、喝茶、吃点心时，第四下仍是原来的饭团生气图：
  用户以前说过反应要合场景，一碗饭吃到一半站起来放符不合适。
- 每次掷点写一条 `execution` 日志（again、p、roll、chosen）。
- 右键「行为」里的开关「被戳烦了偶尔梦想封印」（`noExecution`），默认打开；没有处决图或没有御币图时开关不可用，第四下只举御币。

## 怎么播

`PetAction.execution`，4.1 秒，锁定，优先级 74；结束后和举御币一样再停 2 秒才接受点击。姿态表 8 格：
0 站姿，1–3 已批准的御币三格（逐字节相同），4 放法术，5 炸开，6 收工，7 站姿。

| 时间 | 姿态 | 台词 |
| --- | --- | --- |
| 0–1.0 秒 | 抽出、竖起、举起御币（1,1,2,2,3×6） | 事不过三 / 你自找的 / 说了别闹（轮换） |
| 1.0–2.0 秒 | 御币指向画面，两指夹符，暴怒，怒筋，身边六色光球 | 灵符！梦想封印！ |
| 2.0–2.5 秒 | 光球冲到前面炸开，一大团白金色光 | 同上；整幅画面左右抖 3、−3、2、−2、1、−1、1 点 |
| 2.5–4.1 秒 | 闭眼得意地笑，御币扛在肩上，拳头叉腰 | 退治完毕 / 这下老实了吧 / 哼，收工（轮换） |

- 抖动是宿主在绘制时整体平移（`PetPresentation.shake` → `PetView.shake`），不动窗口，不重画缓存；显示桥冒烟时不抖。
- 减弱动态下保持站姿第一格，台词照常换，不抖。
- 台词气泡用喊叫样式。「灵符「梦想封印」！」九个字在气泡里折不成两行八字，所以写成「灵符！梦想封印！」。

## 素材

`pets/reimu/animations/standing/sources/execution-v1`，工具包 `build/reimu-standing-execution-v1/`。

- 两次 Codex 调用：第一次在御币举起图上改出放法术（x1），在站姿上改出收工（x2）；第二次在放法术图上改出炸开（xb）。机位偏移 0 px。
- 光球和光晕占了大半张画布，所以不设取用矩形：只取和各自底图真正不同的区域（模糊后差值 ≥14，放法术和炸开；收工 ≥30），去噪点、扩边、羽化，预乘混合；其余像素是底图原样。
- 1–3 格是 `gohei-v2` 的原文件字节；`build.py --execution` 和仓库门禁都核对这三格的哈希。
- 160 px 下相邻两格的变化量：放法术对举御币 8198，炸开对放法术 8511，收工对炸开 10512。Harness 0.8.0 计划和帧校验 0 错误 0 警告。
- 已知不足：160 px 下放法术那格的光球只有二十来个像素大，颜色能看出来，但不醒目。

## 接入

- `PetBehavior.swift`：`PetArtwork.execution`、`PetAction.execution`、掷点和 `lastAnnoyed`、可注入的 `executionUnit`、`executionLines`、`presentation(… executionAllowed:)`、`PetPresentation.shake`、`PetLines.executionDraw / executionSpell / executionDone`。
- `main.swift`：`Execution` 姿态表（`--execution-root`）、`executionAvailable / Enabled / Allowed`、菜单开关、素材损坏提示、`PetView.shake`、`--validate-assets` 的 `execution_*`、两项原生自检；处决图缺底图时和其他姿态表一样回退（候选阶段测出来漏了，已补）。
- `build.py --execution`（必须同时带 `--gohei`），钉带确认记录的清单 `fa463276…`，版本 1.51 / build 53；`test_execution.py`；仓库门禁要求 `execution-v1`。

## 用户确认与安装

发出 320 px 和 160 px 的离线合成动图（按运行时的播放表，含抖动，不含气泡）和七个姿势的大图，说明了触发方式、概率是初值、坐着时不触发、
光球在 160 px 下偏小、台词没送审、动图是离线合成的；用户回复「可以，安装」。

- 重新导出：清单 `approval` 改为确认记录，图片不变；`build.py` 改钉 `fa463276…`。
- 构建：在已安装 1.50 的程序包上加 `Execution` 资源和两个 Info.plist 键，用 `build.py` 同一条 `swiftc` 命令换程序本体，改版本号后签名（没有用完整的 `build.py` 命令重建，仍无现成的完整命令）。
- 行为 486 项（新增 7）、原生 71 项（新增 2）、27 个资源包与状态测试、仓库门禁、严格签名通过；`--validate-assets` 全部 `reason` 为 none，处决 8 帧。
- 回退包 `build/reimu-1.51-install-20261112/rollback-1.50-build52.zip`（SHA-256 `e05628b2…`），解包后与被替换的 1.50 逐文件一致、签名有效。
- 17:42 安装，启动日志为 1.51 / build 53。
- **还没验证**：处决真的在应用里放出来（`execution` 日志，chosen 为 true）。要有人站姿时连点四下，平均四次里中一次。6 句新台词没有送 Codex 审读。
