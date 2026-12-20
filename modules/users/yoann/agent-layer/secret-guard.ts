import { spawn } from "node:child_process"
import { fileURLToPath } from "node:url"

const guard = fileURLToPath(new URL("./secret_guard.py", import.meta.url))

export function message(reason: string): string {
  return `Direct secret access blocked (${reason}). Leave this operation to yoann.`
}

// Resolves to the block reason, or an empty string when the call may run.
export function blocked(tool: string, input: unknown): Promise<string> {
  return new Promise(resolve => {
    const child = spawn("python3", ["-I", guard, tool], {
      stdio: ["pipe", "pipe", "ignore"],
      timeout: 3000,
    })
    let output = ""
    child.stdout.on("data", chunk => { output += chunk })
    child.on("error", () => resolve("guard unavailable"))
    child.on("close", code => resolve(code === 0 ? "" : output.trim() || "guard failed"))
    child.stdin.on("error", () => resolve("guard unavailable"))
    child.stdin.end(JSON.stringify(input ?? {}))
  })
}
