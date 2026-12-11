ClaudePet ✳︎  —  github.com/KatherineCheung/ClaudePet

a little pixel robot that keeps you company through the workday
                 陪你过一天工作的像素小机器人

Needs macOS 13 or later (Apple Silicon or Intel).
需要 macOS 13 或更新版本（Apple 芯片、Intel 都可以）。

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

ENGLISH

1. Install
   Drag ClaudePet.app into the Applications folder.

2. First launch (macOS will block it once)
   This app isn't from the App Store, so macOS says it "can't be opened".
   That's expected. Do this once:
   • macOS 15 or later: double-click ClaudePet, click "Done", then open
     System Settings → Privacy & Security, scroll down, click "Open Anyway"
     next to ClaudePet, and enter your password.
   • macOS 13 / 14: right-click ClaudePet → Open → Open.
   Or, in Terminal:
     xattr -dr com.apple.quarantine /Applications/ClaudePet.app

3. Using it
   • It sits in the bottom-right corner. Click its body to open the task
     panel; right-click for the tool ring; drag it anywhere; fling it!
   • The little robot in the menu bar opens a status card.
     (On a MacBook with a notch the icon can hide behind the notch:
     ⌘-drag it to the right, or turn off some other menu bar icons.)
   • Settings (⚙ in the panel): language, what it calls you, its name,
     lunch / break / end-of-day reminders, sounds and more.
   • It asks for Calendar access so it can remind you before meetings.
     Saying no is fine.
   • Start at login: System Settings → General → Login Items → add ClaudePet.
   • Beta: Settings → "Watch Claude app (chat / Cowork)". The pet turns its
     gears while Claude replies and tells you when it's done (if you switched
     away). Needs Accessibility permission: System Settings → Privacy &
     Security → Accessibility → turn on ClaudePet. It only reads button names
     in the Claude window, never your conversations.

4. Optional: Claude Code extras
   If you use Claude Code (claude.ai/code), ClaudePet can:
   • show when Claude Code is working or waiting for your approval.
     Open ClaudePet once, then in Terminal type "python3 " and drag
     install-hooks.py (in this window) onto it, then press Return.
     It backs up ~/.claude/settings.json and only adds ClaudePet's hooks.
     (They only write small status files on your Mac. Nothing is sent anywhere.)
   • write up your day (off by default; turn on "Daily work summary" in
     Settings): "Summarize today" opens Terminal and asks Claude
     to draft a summary from your finished tasks and today's git commits.
     You can edit the instructions in Settings → "Edit summary prompt".

Your data lives in ~/Library/Application Support/ClaudePet/

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

中文

1. 安装
   把 ClaudePet.app 拖进「应用程序」文件夹。

2. 第一次打开（macOS 会拦一次）
   这个 App 不是从 App Store 下载的，macOS 会说「无法打开」，这是正常的。只需要做一次：
   • macOS 15 及以上：双击 ClaudePet，点「完成」；打开 系统设置 → 隐私与安全性，
     往下滑，在 ClaudePet 旁边点「仍要打开」，输入密码。
   • macOS 13 / 14：右键 ClaudePet → 打开 → 打开。
   也可以在「终端」里运行：
     xattr -dr com.apple.quarantine /Applications/ClaudePet.app

3. 怎么玩
   • 它待在屏幕右下角。点身体打开任务面板；右键出工具环；可以拖到任何地方，也可以甩飞它！
   • 菜单栏上的小机器人点开是一张状态卡片。
     （有刘海的 MacBook 上，图标可能被刘海挡住：按住 ⌘ 把它拖到右边，或者关掉几个别的菜单栏图标。）
   • 设置（面板里的 ⚙）：语言、它怎么称呼你、它的名字、午饭 / 久坐 / 下班总结提醒、提示音等。
   • 它会请求读取日历，用来在开会前提醒你；不给也没关系。
   • 开机自启：系统设置 → 通用 → 登录项 → 添加 ClaudePet。
   • 实验功能：设置 →「感知 Claude App（聊天 / Cowork）」。Claude 回复时宠物转齿轮，
     你切走了它会告诉你「Claude 回完啦」。需要在 系统设置 → 隐私与安全性 → 辅助功能
     里打开 ClaudePet。它只看 Claude 窗口里按钮的名字，不读你的对话。

4. 可选：配合 Claude Code
   如果你用 Claude Code（claude.ai/code），ClaudePet 还能：
   • 显示 Claude Code 正在干活、或在等你批准操作。
     先打开一次 ClaudePet，然后在「终端」里输入 "python3 "（后面有个空格），
     把这个窗口里的 install-hooks.py 拖进去，按回车。
     它会先备份 ~/.claude/settings.json，只加 ClaudePet 自己的 hook。
     （hook 只在你电脑上写几个小状态文件，不联网。）
   • 总结今天（默认关闭，在设置里打开「每天下班总结」）：点「总结今天」会打开终端，请 Claude 根据你完成的任务和今天的 git 提交写一份总结草稿。
     指令可以在 设置 →「编辑总结指令」里改。

数据保存在 ~/Library/Application Support/ClaudePet/
