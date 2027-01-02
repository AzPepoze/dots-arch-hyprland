export type Tools = Record<string, number>

export type Diff = {
  files: number | null
  added: number | null
  removed: number | null
}

export type Worker = {
  repo: string
  id: string
  name: string
  backend: string
  model: string
  state: string
  elapsedS: number | null
  idleS: number | null
  effort: string
  tools: Tools
  diff: Diff
  tokens: string
  cost: string
  outTokens: number | null
  thinkMs: number | null
  waitMs: number | null
  turns: number | null
  toolMs: number | null
  tail: string[]
}

declare module 'claude-code' {
  interface PluginState {
    'opencode': {
      workers: Shaped<Worker[]>
      error: string
      selected: string
      log: string[]
      today: number
      stopTarget: string
      logFilter: string
    }
  }
}
