#!/bin/bash
# 本机实测「帮我办事」：经真实面板和真实 Skydive 走一次交接。只用一句无害的试填话，核对后由预览自己撤回；
# 不发送，不覆盖已有文字（输入框非空时交接本身就会拒绝），结束后把原来的前台应用切回去。
# 注意：草稿进入 Skydive 的输入框且 Skydive 在前台时，Skydive 会开一个几秒钟的会话。
# 用法：errand_live_check.sh trusted|launchservices [预览 App 路径] [报告输出目录]
#   trusted         从当前终端直接运行可执行文件（沿用终端所属 App 的辅助功能授权）
#   launchservices  用 open 启动（预览自己的授权身份；未授权时走手动交接）
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; root="$here/../../build/reimu-1.60-skydive-preview"
mode="${1:-trusted}"; app="${2:-$root/灵梦桌宠 1.60 预览.app}"; dir="${3:-$root/records/live}"
bin="$app/Contents/MacOS/ReimuPetSkydivePreview"; out="$dir/$mode.json"; mkdir -p "$dir"; rm -f "$out"
front="$(lsappinfo info -only bundleid "$(lsappinfo front)" 2>/dev/null | sed -n 's/.*="\(.*\)"/\1/p')"
if [ "$mode" = trusted ]; then "$bin" --errand-live-check "$out" --errand-live-quit >/dev/null 2>&1 &
else open -n "$app" --args --errand-live-check "$out" --errand-live-quit; fi
for _ in $(seq 1 40); do [ -s "$out" ] && break; sleep 0.5; done
[ -n "$front" ] && open -b "$front" 2>/dev/null || true
cat "$out"
