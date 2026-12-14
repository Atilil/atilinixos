import json
import runpy
import sys
from pathlib import Path


try:
    args = json.load(sys.stdin)["tool_input"]
    guard = Path(__file__).resolve().parents[2] / "agent-layer/nix_guard.py"
    command = runpy.run_path(str(guard))["guarded"](args["command"], args.get("run_in_background"))
except Exception:
    print("Run one Nix operation at a time as a standalone foreground command.", file=sys.stderr)
    sys.exit(2)

if command:
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": "ask",
        "permissionDecisionReason": "Confirmer cette opération Nix lourde ?",
        "updatedInput": {**args, "command": command},
    }}))
