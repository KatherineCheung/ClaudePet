# ClaudePet ✳︎

停在桌面角落的像素小机器人，陪你过一天的工作。
A pixel robot that lives in the corner of your Mac and keeps you company through the workday: task panel, lunch / break / end-of-day reminders, focus timer, meeting reminders, Claude Code status, outfits, custom colors. English and 中文.

## 安装 / Install
需要 macOS 13 以上（Apple 芯片或 Intel）。Needs macOS 13+ (Apple Silicon or Intel).

**直接下载 / Download:** 到 [Releases](../../releases/latest) 下载 `ClaudePet.dmg`，把 ClaudePet 拖进「应用程序」。
第一次打开 macOS 会拦一次（没有付费开发者签名）：系统设置 → 隐私与安全性 → 「仍要打开」。
Download `ClaudePet.dmg` from Releases, drag it to Applications. The first launch is blocked once (no paid developer signature): System Settings → Privacy & Security → "Open Anyway".

**让 Claude Code 帮你装 / Let Claude Code install it:** 把这句话发给 Claude Code / paste this into Claude Code:
> Install ClaudePet from https://github.com/KatherineCheung/ClaudePet: download the latest release's ClaudePet.dmg, copy ClaudePet.app into /Applications and open it. Then run its `scripts/install-hooks.py` so the pet can show my Claude Code status, and show me what it changed.

**自己编译 / Build from source:** 需要 Xcode Command Line Tools（`xcode-select --install`）。
```bash
./build.sh && open ClaudePet.app
```

## 操作
- **点身体**：打开 / 收起面板（Esc 也能收起）；面板右上角 ⚙︎ 是设置
- **鼠标在头顶来回划**：摸头，冒爱心、脸红
- **点手**：击掌；**点脚**：怕痒蹦起来；星芒形态点光芒会转圈
- **连点 5 下**：晕了 @_@
- **拖它**：换位置，下次启动会记住
- **换颜色**：设置 →「颜色」，7 种预设（陶土橙、樱花粉、向日葵、薄荷绿、天空蓝、薰衣草、石墨灰），最后一格彩虹是自定义取色；面板、菜单栏图标和卡片一起变
- **右键它**：身边弹出一圈像素图标（工具环），它举起手看着你指的那个，鼠标停上去会显示名字：
  - 内圈：📋 打开面板 · ➕ 添加任务 · 🎧 专注（再选 25 / 50 分钟；专注中变成 ⏹ 结束）· 🔕 安静 1 小时（已静音时变成 🔔 恢复）
  - 外圈：躲到屏幕边上 · ✳︎ 切换形态 · ☑ 总结今天到打卡 · 🙂 今天心情（再选 😄 😐 😮‍💨）· 👟 我刚活动过
  - 点空白处、按 Esc、再右键一次，或者切到别的窗口，工具环都会收回去
- **菜单栏**：图标是同款像素小机器人，旁边是还没做完的任务数（专注时加 `🎧18m`）；安静模式时它眯着眼，躲起来时变淡。
  点它会掉下来一张像素卡片：小机器人跟你打招呼、今日进度条、完成数 / 🍅 / ⚙ 零件、最要紧的任务和下一个会议、今天心情，
  下面 8 个按钮：躲到边上 / 叫出来、任务面板、专注 25′（或结束专注）、安静 1h（或恢复）、打卡总结、变个形、数据文件、退出。点别处或按 Esc 收起

## 躲起来（不会完全消失）
- 右键「躲到屏幕边上」或菜单栏「躲到边上」：它会贴到离得近的那一侧屏幕边，只露出两只扒着边的小手，像书签一样
- 小手时不时敲两下，偶尔探出一只眼睛偷看你；鼠标移上去它会探头挥手
- 躲着的时候普通的唠叨不会打扰你；需要你回应的提醒（午饭、久坐、会议、截止等）会让小手狂挥、冒出 `!` 并响一声
- 点小手它就蹦回原来的位置，刚才存着的提醒会接着说

## 工作时长倒计时
- 面板最上面一张小卡片：上午「距离午休」、午休「还能歇」、下午「距离下班」，秒级倒计时
- 下面是三段像素时间轴（上午 / 午休 / 下午），小三角指着现在；还显示「今天已工作 X / 6 小时 30 分」
- 上班前显示「距离开工」，下班后显示「下班啦 🎉」和加班时长（4 小时以内）；周末不倒计时
- 时间在设置里改：「上下班」默认 9:30–18:00，「午休」默认 12:00–14:00

## 称呼 & 名字
- 第一次见面它会问「以后我该怎么称呼你？」，点「告诉你」直接跳到设置
- 设置页最上面：「怎么称呼你」（可以自己填，或点 老板 / 同学 / 大佬 / 打工人 / 主人），「给它起个名字」（默认 Claude）
- 设好之后，早安、吃饭、久坐、打卡、开会、欢迎回来这些话都会带上你的称呼，面板标题变成「小张的今日工作」，菜单栏卡片也会叫你；它的名字会出现在菜单栏卡片底部
- 清空称呼就恢复叫「你」

## 提示自动收起
- 带按钮的提示（午饭、久坐、打卡总结、会议、专注完成、心情、称呼等）不理它的话，默认 1 分钟后自动收起；设置里「提示自动收起」可选 30 秒 / 1 / 2 / 5 分钟
- 鼠标停在气泡上不会收；你离开电脑时先留着，回来后再给一整段时间
- 收起后提醒照旧会再来：午饭 15 分钟后、久坐和打卡总结 10 分钟后再问一次
- 躲在屏幕边时，小手挥 2 分钟就停下，提醒还存着，点小手会接着说

## 散步 & 甩飞
- 你在用电脑、它没事做的时候，大约每几分钟会自己横着走一小段（一格一格 3px 地挪），走到屏幕边会掉头；设置里可以关掉「自己在屏幕上散步」
- 拖住它**用力一甩**就会飞出去：转着圈飞、撞到屏幕边会反弹、落到屏幕底部弹几下才停；摔得太重会晕。轻轻拖动放下还是停在原地

## 零件 & 装扮
- 挣零件 ⚙：完成任务 +3、专注一轮 +2、久坐提醒点「去了！」+1、心情签到 +1、打卡总结 +5（签到和总结每天各一次），一开始送 5 个
- 面板右上角 👕 打开装扮页，用零件兑换：🌱 小草 5、📡 小天线 8、🎀 领结 10、🎉 派对帽 12、🕶️ 墨镜 15、🧣 围巾 15、🎅 圣诞帽 20、👑 王冠 40
- 帽子 / 脸 / 脖子各能戴一件，可以混搭；两种形态都能戴；专注和开会时帽子会摘下来换耳机

## 心情签到
每天早上第一次打招呼时问你心情（😄 不错 / 😐 一般 / 😮‍💨 有点累）。选「有点累」当天久坐提醒会缩短到 30 分钟。设置页能看到最近 7 天的心情。

## 专注（番茄钟）
- 右键 →「🎧 专注 25 / 50 分钟」，或面板底部「🎧 专注 25 分钟」，或任务行上的 🎧（专注这个任务）
- 专注时戴耳机敲电脑，头顶显示倒计时，菜单栏显示 `🎧18m`；午饭、久坐、打卡、进度播报都先挡住（截止和会议提醒照常）
- 点倒计时可以提前结束；完成后撒花，可选「休息 5 分钟 / 再来一轮 / 更新进度」，休息结束会叫你回来
- 面板里显示今天完成了几个 🍅

## 会议提醒
- 读取 Mac「日历」App 里接下来 14 小时的会议（只读），默认提前 5 分钟提醒，可在设置里改成 10 / 15 分钟或关闭
- 如果会议里有腾讯会议 / Zoom / Google Meet / Teams / 飞书等链接，提醒里会有「打开会议链接」按钮
- 开会期间戴着耳机，不发其他提醒；已拒绝的会议和全天事件会跳过
- 用 Google 日历的话：系统设置 → 互联网账户 → 添加 Google 账户，勾选「日历」

## Claude Code 状态
- 需要在 `~/.claude/settings.json` 里加 5 个 hook：运行 `python3 scripts/install-hooks.py`（先备份成 `settings.json.bak-claudepet-*`，已有的 hook 不动）。每次事件只运行本地脚本 `cc-hook.py`，把会话状态写到 `~/Library/Application Support/ClaudePet/cc/`，不联网
- 脚本由 App 第一次启动时生成，所以先打开一次 ClaudePet 再装 hook
- Claude Code 在干活 → 宠物转齿轮；等你批准操作 → 挥手 +「Claude Code 在等你批准一个操作（项目名）」；干了 20 秒以上做完 →「Claude Code 做完啦 ✅」
- 不想要了：设置里关掉「感知 Claude Code 状态」，或者从 settings.json 删掉 `hooks` 里指向 `cc-hook.py` 的几项

## 感知 Claude App（聊天 / Cowork）· 实验
- 设置里打开「感知 Claude App（聊天 / Cowork）· 实验」，再按提示在 系统设置 → 隐私与安全性 → 辅助功能 里打开 ClaudePet
- Claude 正在回复时宠物转齿轮；你切到别的窗口、Claude 回了 8 秒以上并回完 →「Claude 回完啦 ✅」；安静模式下不响铃
- 原理：用 macOS 辅助功能每 1.5 秒看一眼 Claude 窗口里**按钮的名字**（比如「Stop response」出现 = 正在回复），不读对话内容
- 只能看到 Claude 窗口当前显示的那个对话；聊天和 Code 已验证，Cowork 还没验证
- 判断规则在 `~/Library/Application Support/ClaudePet/claude-watch.json`（按钮名字的正则），Claude App 改版后可以直接改规则，不用重新编译；`"log": true` 会把按钮名字的变化记到 `claude-watch.log` 方便排查（会包含侧边栏的对话标题）
- 本地 `./build.sh` 编译的签名只认 bundle id，重新编译后辅助功能权限不会失效；`package.sh` 打包的发布版用普通签名，更新版本后需要重新打开一次权限

## 电脑状态
- CPU 持续 45 秒超过 85%：身体发红、冒汗，并问你是不是有程序卡住了（30 分钟最多说一次）
- 电量降到 20%、10% 且没插电：变灰，头顶出现闪烁的小电池，提醒你充电；插上电会说「好舒服」

## 一天的节奏（时间都能在设置里改）
| 时间 | 它会做什么 |
|---|---|
| 每天第一次看到你 | 早安，告诉你今天最要紧的任务 |
| 12:00 | 端着饭碗提醒你去吃饭（可推迟 15 分钟） |
| 连续用电脑 45 分钟 | 轮流提醒喝水 / 走动上厕所 / 伸懒腰（可推迟 10 分钟） |
| 任务截止前 1 小时、已过期 | 发抖 + 提示音 |
| 17:53 | 拿着写字板提醒你打卡，点「开始总结」就开始 |
| 23:00–7:00，或你离开超过 3 分钟 | 睡觉 |

久坐计时用的是 macOS 的键盘/鼠标空闲时间：离开超过 3 分钟就算活动过，回来会说「欢迎回来」。

## 下班总结是怎么工作的
点「✍️ 开始总结」后，会在终端里打开一个 Claude Code 会话（工作目录在设置里「总结在哪个文件夹里跑」，默认主目录），按
`~/Library/Application Support/ClaudePet/summary-prompt.md` 里的指令：
收集宠物任务清单和今天的 git 提交，整理成工作记录给你看；如果你接了日报 / 打卡工具（MCP），**你确认后**才写进去。
指令文件可以在设置里点「编辑总结指令」修改。需要先装好 [Claude Code](https://claude.com/claude-code)。

## 状态一览
待机、敲电脑（有任务的工作时间）、喝水、吃饭、走路、伸展（踩高跷）、思考（转齿轮）、写总结、庆祝、担心、睡觉。动作都是逐帧跳变，所以有机械感。

## 语言 / Language
设置最上面可以选「跟随系统 / 中文 / English」。新装的默认跟随系统语言；所有台词、面板、右键工具环和菜单栏卡片都有英文版。

## 发给朋友
```bash
./package.sh
```
生成 `dist/ClaudePet.dmg`（Apple 芯片 + Intel，macOS 13 以上），里面附带中英文使用说明。没有 Apple 开发者签名，朋友第一次打开需要在「系统设置 → 隐私与安全性」点「仍要打开」。总结用的工作目录在设置里「总结在哪个文件夹里跑」，默认是用户主目录。

## 编译
```bash
./build.sh && open ClaudePet.app
```
开机自启：系统设置 → 通用 → 登录项 → 添加 `ClaudePet.app`。

## 数据
`~/Library/Application Support/ClaudePet/tasks.json`，外部修改后 2 秒内自动生效：
```json
{ "version": 2,
  "settings": { "skin": "bot", "breakEvery": 45, "lunchAt": "12:00", "summaryAt": "17:53", "interval": 60, "sound": "on" },
  "tasks": [ { "title": "交周报", "progress": 60, "due": "2026-11-26T18:00:00+08:00" } ] }
```
