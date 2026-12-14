import { spawn } from "node:child_process"
import { fileURLToPath } from "node:url"

const guard = fileURLToPath(new URL("./secret_guard.py", import.meta.url))

export function blocked(tool: string, input: unknown): Promise<boolean> {
  return new Promise(resolve => {
    const child = spawn("python3", ["-I", guard, tool], {
      stdio: ["pipe", "ignore", "ignore"],
      timeout: 3000,
    })
    child.on("error", () => resolve(true))
    child.on("close", code => resolve(code !== 0))
    child.stdin.on("error", () => resolve(true))
    child.stdin.end(JSON.stringify(input ?? {}))
  })
}
