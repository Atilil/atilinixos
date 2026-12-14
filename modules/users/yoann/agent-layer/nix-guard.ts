import { execFileSync } from "node:child_process"
import { fileURLToPath } from "node:url"

const guard = fileURLToPath(new URL("./nix_guard.py", import.meta.url))

export function guarded(command: string, background = false) {
  if (!/nix|nh/.test(command)) return ""
  return execFileSync("python3", ["-I", guard, background ? "background" : "foreground"], {
    input: command,
    encoding: "utf8",
    timeout: 3000,
  }).trim()
}
