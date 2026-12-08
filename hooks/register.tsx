import { atom, read, update } from 'claude-code'
import type { Register } from 'claude-code'

import type { Worker } from '../types'

// ============================
// Config
// ============================

const PANE = 'opencode-workers'
const POLL_MS = 2000
const TAIL_LINES = 3
const FIELD_SEP = '\u001f'

// One line per worker: name, model, state, elapsed, changed, then the log tail.
const PROBE = `
root=/tmp/wk/$(basename "$PWD")-$(echo "$PWD" | cksum | cut -d' ' -f1)
wk status 2>/dev/null | while read -r name backend state rest; do
  case "$state" in done) state="$state $(echo "$rest" | awk '{print $1}')"; rest=$(echo "$rest" | cut -d' ' -f2-);; esac
  elapsed=$(echo "$rest" | awk '{print $1}')
  changed=$(echo "$rest" | awk '{print $2}')
  model=$(cat "$root/$name.model" 2>/dev/null || echo "$backend")
  tail=$(tail -n ${TAIL_LINES} "$root/$name.log" 2>/dev/null | sed 's/\\x1b\\[[0-9;]*m//g' | cut -c1-120 | tr '\\n' '${FIELD_SEP}')
  printf '%s\\t%s\\t%s\\t%s\\t%s\\t%s\\n' "$name" "$model" "$state" "$elapsed" "$changed" "$tail"
done
`

// ============================
// State
// ============================

const workers = atom({ plugin: 'opencode', key: 'workers' } as const, [], { shape: 'workers-1' })
const error = atom({ plugin: 'opencode', key: 'error' } as const, '')

// ============================
// Helpers
// ============================

function parse(text: string): Worker[] {
  return text
    .split('\n')
    .filter(line => line.trim() !== '')
    .map(line => {
      const [name = '', model = '', state = '', elapsed = '', changed = '', tail = ''] = line.split('\t')
      return { name, model, state, elapsed, changed, tail: tail.split(FIELD_SEP).filter(Boolean) }
    })
}

function stateColor(state: string): string {
  if (state === 'running') return 'yellow'
  if (state === 'done rc=0') return 'green'
  return 'red'
}

// ============================
// Main logic
// ============================

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({ name: 'wk', description: 'Show opencode-workers (wk) progress in a pane' })
    const cwd = await $.session.cwd()
    $.clock.every(POLL_MS, async () => {
      const ran = await $.process.run(['bash', '-c', PROBE], { cwd })
      await update($, workers, () => parse(ran.stdout))
      await update($, error, () => (ran.exitCode === 0 ? '' : ran.stderr.slice(0, 200)))
    })
    void $.ui.open({ id: PANE, title: 'Workers' })

    return next(e)
  })

  on('command.run', { command: 'wk' }, async $ => {
    await $.ui.open({ id: PANE, title: 'Workers' })

    return { text: 'Workers pane opened.' }
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text } = $.ui.resolve(e)
    const list = await read($, workers)
    const failed = await read($, error)
    const active = list.filter(w => w.state === 'running')
    const finished = list.filter(w => w.state !== 'running')

    return (
      <Box flexDirection="column">
        {failed !== '' && <Text color="red">{failed}</Text>}
        {list.length === 0 && <Text dimColor>No wk workers in this repo.</Text>}
        {active.map(w => (
          <Box flexDirection="column" marginBottom={1}>
            <Text>
              <Text bold>{w.name}</Text> <Text color={stateColor(w.state)}>{w.state}</Text> {w.elapsed} · {w.changed} files
            </Text>
            <Text dimColor>{w.model}</Text>
            {w.tail.map(line => (
              <Text dimColor wrap="truncate">  {line}</Text>
            ))}
          </Box>
        ))}
        {finished.map(w => (
          <Text>
            <Text color={stateColor(w.state)}>{w.state === 'done rc=0' ? 'done' : w.state}</Text> {w.name} <Text dimColor>{w.model} · {w.changed} files</Text>
          </Text>
        ))}
      </Box>
    )
  })
}
