#!/usr/bin/env python3
"""Add ClaudePet's Claude Code hooks to ~/.claude/settings.json.

把 ClaudePet 的 hook 加进 ~/.claude/settings.json，让桌宠知道 Claude Code 在干活 / 等你批准。
- 先备份原文件（settings.json.bak-claudepet-<时间>）
- 只追加，不改动已有的 hook；重复运行不会加两遍
- hook 只运行本地脚本 cc-hook.py（ClaudePet 第一次启动时生成），不联网

Run with --remove to take them out again. / 加 --remove 可以删掉。
"""
import json, os, shutil, sys, time

SETTINGS = os.path.expanduser("~/.claude/settings.json")
SCRIPT = os.path.expanduser("~/Library/Application Support/ClaudePet/cc-hook.py")
COMMAND = '/usr/bin/python3 "$HOME/Library/Application Support/ClaudePet/cc-hook.py"'
EVENTS = {"UserPromptSubmit": None, "PostToolUse": "*", "Notification": None, "Stop": None, "SessionEnd": None}


def ours(entry):
    return any("ClaudePet/cc-hook.py" in h.get("command", "") for h in entry.get("hooks", []))


def main():
    remove = "--remove" in sys.argv
    if not remove and not os.path.exists(SCRIPT):
        sys.exit("cc-hook.py not found. Open ClaudePet once first. / 找不到 cc-hook.py，请先打开一次 ClaudePet。")
    data = {}
    if os.path.exists(SETTINGS):
        with open(SETTINGS, encoding="utf-8") as f:
            data = json.load(f)
        backup = f"{SETTINGS}.bak-claudepet-{time.strftime('%Y%m%d-%H%M%S')}"
        shutil.copy2(SETTINGS, backup)
        print("backup:", backup)
    else:
        os.makedirs(os.path.dirname(SETTINGS), exist_ok=True)
    hooks = data.setdefault("hooks", {})
    changed = []
    for event, matcher in EVENTS.items():
        lst = hooks.setdefault(event, [])
        if remove:
            keep = [e for e in lst if not ours(e)]
            if len(keep) != len(lst):
                changed.append(event)
            if keep:
                hooks[event] = keep
            else:
                del hooks[event]
            continue
        if any(ours(e) for e in lst):
            continue
        entry = {"hooks": [{"type": "command", "command": COMMAND}]}
        if matcher:
            entry = {"matcher": matcher, **entry}
        lst.append(entry)
        changed.append(event)
    if not hooks:
        del data["hooks"]
    with open(SETTINGS, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")
    verb = "removed" if remove else "added"
    print(f"{verb}: {', '.join(changed) if changed else 'nothing (already done)'}")


if __name__ == "__main__":
    main()
