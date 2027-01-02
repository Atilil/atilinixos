import { readFileSync } from "node:fs"
import { homedir } from "node:os"
import { join } from "node:path"

// The Headroom plugin of Noctalia already polls both providers and caches the
// numbers without credentials, so every pi session reads them from there.
const cachePath = join(process.env.XDG_STATE_HOME || join(homedir(), ".local/state"), "noctalia/plugins/data/ayagmar/headroom/cache.json")

export type Quota = { usedPercent: number; resetsAt: number }
export type Account = { snapshot?: { fetchedAt: number; windows: (Quota & { kind: string; periodSeconds: number })[] } }

export function readAccounts(): Record<string, Account> {
  try {
    const cache = JSON.parse(readFileSync(cachePath, "utf8"))
    return cache?.version === 2 ? cache.accounts ?? {} : {}
  } catch {
    return {}
  }
}

export function isFresh(account: Account | undefined, now: number): boolean {
  const data = account?.snapshot
  return !!data && Number.isFinite(data.fetchedAt) && data.fetchedAt <= now && now - data.fetchedAt <= 900 &&
    Array.isArray(data.windows)
}

export function quota(account: Account | undefined, weekly: boolean, now: number): Quota | undefined {
  if (!isFresh(account, now)) return
  return account!.snapshot!.windows.find(w => w?.kind === (weekly ? "weekly" : "session") &&
    w.periodSeconds === (weekly ? 604800 : 18000) && Number.isFinite(w.usedPercent) &&
    w.usedPercent >= 0 && w.usedPercent <= 100 && Number.isFinite(w.resetsAt) && w.resetsAt > now)
}
