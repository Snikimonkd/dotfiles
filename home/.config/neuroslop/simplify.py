import hashlib
import json
import subprocess
import sys
import tempfile
from pathlib import Path


def snapshot(cwd):
    root = subprocess.run(
        ["git", "rev-parse", "--show-toplevel"], cwd=cwd, capture_output=True
    )
    if root.returncode:
        return None

    repo = Path(root.stdout.decode().rstrip("\n"))
    status = subprocess.check_output(
        ["git", "status", "--porcelain=v2", "--branch", "-z", "--no-renames", "-uall"], cwd=repo
    )
    digest = hashlib.sha256(status)
    # Status alone stays the same when editing an already dirty file.
    for entry in status.split(b"\0"):
        if not entry or entry.startswith(b"#"):
            continue
        name = entry.split(b" ", {b"1": 8, b"u": 10, b"?": 1}[entry[:1]])[-1]
        try:
            stat = (repo / name.decode(errors="surrogateescape")).lstat()
        except FileNotFoundError:
            continue
        digest.update(str(stat.st_mtime_ns).encode())
    return digest.hexdigest()


event = json.load(sys.stdin)
if event.get("stop_hook_active"):
    sys.exit()

key = hashlib.sha256(event["session_id"].encode()).hexdigest()
state = Path(tempfile.gettempdir()) / f"codex-simplify-{key}"
if event["hook_event_name"] == "UserPromptSubmit":
    state.write_text(snapshot(event["cwd"]) or "")
elif state.exists():
    before = state.read_text()
    state.unlink()
    if before and before != snapshot(event["cwd"]):
        instructions = Path(__file__).with_name("AGENTS.md").read_text()
        section = instructions.split("## Упрощение кода после внесения изменений\n", 1)[1]
        print(json.dumps({"decision": "block", "reason": section.split("\n## ")[0].strip()}))
