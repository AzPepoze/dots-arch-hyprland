export type Worker = {
  name: string
  model: string
  state: string
  elapsed: string
  changed: string
  tail: string[]
}

declare module 'claude-code' {
  interface PluginState {
    'claudecode-opencode-plugin': { workers: Shaped<Worker[]>; error: string; selected: string; log: string[] }
  }
}
