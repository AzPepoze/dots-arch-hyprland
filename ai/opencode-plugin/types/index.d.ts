export type Worker = {
  name: string
  model: string
  state: string
  elapsed: string
  changed: string
  cmds: string
  tokens: string
  cost: string
  tail: string[]
}

declare module 'claude-code' {
  interface PluginState {
    'opencode': { workers: Shaped<Worker[]>; error: string; selected: string; log: string[] }
  }
}
