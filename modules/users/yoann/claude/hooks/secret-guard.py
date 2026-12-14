import json
import runpy
import sys
from pathlib import Path


try:
    event = json.load(sys.stdin)
    guard = Path(__file__).resolve().parents[2] / "agent-layer/secret_guard.py"
    if not runpy.run_path(str(guard))["blocked"](event["tool_name"].lower(), event["tool_input"]):
        sys.exit(0)
except Exception:
    pass

print("Direct secret access blocked. Leave this operation to yoann.", file=sys.stderr)
sys.exit(2)
