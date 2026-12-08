import { atom, read, update } from 'claude-code'
import type { Register } from 'claude-code'

import type { Worker } from '../types'

// ============================
// Config
// ============================

const PANE = 'opencode-workers'
const POLL_MS = 2000
const CARD_TAIL_LINES = 1
const LOG_LINES = 400
const LINE_WIDTH = 160
const FIELD_SEP = '\u001f'
const ANSI = /\u001b\[[0-9;]*m/g

type Status = { icon: string; color: string; label: string }

const STATUS_RUNNING: Status = { icon: '◐', color: '#E0A526', label: 'running' }
const STATUS_DONE: Status = { icon: '✔', color: '#5FB878', label: 'done' }
const STATUS_STOPPED: Status = { icon: '■', color: '#8A8F98', label: 'stopped' }
const STATUS_FAILED: Status = { icon: '✘', color: '#E5534B', label: 'failed' }
const TITLE = 'OpenCode workers'
const FILES_COLOR = '#5DADE2'
const CMDS_COLOR = '#B48EAD'
const TOKENS_COLOR = '#E5C07B'

// One line per worker: name, model, state, elapsed, changed, last log line(s).
const KEEP_FINISHED_SECONDS = 600

const STATUS_PROBE = `
root=/tmp/opencode-workers/$(basename "$PWD")-$(echo "$PWD" | cksum | cut -d' ' -f1)
opencode-workers status 2>/dev/null | while read -r name backend state rest; do
  case "$state" in done) state="$state $(echo "$rest" | awk '{print $1}')"; rest=$(echo "$rest" | cut -d' ' -f2-);; esac
  elapsed=$(echo "$rest" | awk '{print $1}')
  changed=$(echo "$rest" | awk '{print $2}')
  cmds=$(echo "$rest" | awk '{print $4}')
  tokens=$(echo "$rest" | awk '{print $6}')
  cost=$(echo "$rest" | awk '{print $8}' | tr -d '$')
  if [ -f "$root/$name.done" ]; then
    age=$(( $(date +%s) - $(stat -c %Y "$root/$name.done") ))
    [ "$age" -gt ${KEEP_FINISHED_SECONDS} ] && continue
  fi
  model=$(cat "$root/$name.model" 2>/dev/null || echo "$backend")
  tail=$(tail -n ${CARD_TAIL_LINES} "$root/$name.log" 2>/dev/null | cut -c1-${LINE_WIDTH} | tr '\\n' '${FIELD_SEP}')
  printf '%s\\t%s\\t%s\\t%s\\t%s\\t%s\\t%s\\t%s\\t%s\\n' "$name" "$model" "$state" "$elapsed" "$changed" "$cmds" "$tokens" "$cost" "$tail"
done
`

const LOG_PROBE = `
root=/tmp/opencode-workers/$(basename "$PWD")-$(echo "$PWD" | cksum | cut -d' ' -f1)
tail -n ${LOG_LINES} "$root/$1.log" 2>/dev/null | cut -c1-${LINE_WIDTH}
`

// ============================
// State
// ============================

const workers = atom({ plugin: 'opencode', key: 'workers' } as const, [], { shape: 'workers-3' })
const error = atom({ plugin: 'opencode', key: 'error' } as const, '')
const selected = atom({ plugin: 'opencode', key: 'selected' } as const, '')
const log = atom({ plugin: 'opencode', key: 'log' } as const, [])

// ============================
// Helpers
// ============================

function clean(text: string): string {
  return text.replace(ANSI, '')
}

function parse(text: string): Worker[] {
  return text
    .split('\n')
    .filter(line => line.trim() !== '')
    .map(line => {
      const [name = '', model = '', state = '', elapsed = '', changed = '', cmds = '', tokens = '', cost = '', tail = ''] = line.split('\t')
      const lines = clean(tail).split(FIELD_SEP).filter(Boolean)
      return { name, model, state, elapsed, changed, cmds, tokens: formatTokens(tokens), cost, tail: lines }
    })
    .sort(byRunningFirst)
}

function byRunningFirst(a: Worker, b: Worker): number {
  return Number(b.state === 'running') - Number(a.state === 'running')
}

function formatTokens(raw: string): string {
  const count = Number(raw)
  if (!Number.isFinite(count) || raw === '' || raw === '-') return '-'
  if (count >= 1_000_000) return `${(count / 1_000_000).toFixed(1)}M`
  if (count >= 1_000) return `${Math.round(count / 1_000)}k`
  return String(count)
}

function statusOf(state: string): Status {
  if (state === 'running') return STATUS_RUNNING
  if (state === 'done rc=0') return STATUS_DONE
  if (state === 'done rc=143') return STATUS_STOPPED
  return STATUS_FAILED
}

// ============================
// Main logic
// ============================

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({ name: 'opencode', description: 'Show OpenCode workers in a pane' })
    const cwd = await $.session.cwd()
    $.clock.every(POLL_MS, async () => {
      const ran = await $.process.run(['bash', '-c', STATUS_PROBE], { cwd })
      await update($, workers, () => parse(ran.stdout))
      await update($, error, () => (ran.exitCode === 0 ? '' : ran.stderr.slice(0, 200)))
      const name = await read($, selected)
      if (name === '') return
      const tailed = await $.process.run(['bash', '-c', LOG_PROBE, 'log', name], { cwd })
      await update($, log, () => clean(tailed.stdout).split('\n').filter(line => line !== ''))
    })
    void $.ui.open({ id: PANE, title: 'OpenCode workers' })

    return next(e)
  })

  on('command.run', { command: 'opencode' }, async $ => {
    await $.ui.open({ id: PANE, title: 'OpenCode workers' })

    return { text: 'OpenCode workers pane opened.' }
  })

  on('ui.render', { component: 'Pane', requestId: PANE }, async ($, e) => {
    const { Box, Text, Button } = $.ui.resolve(e)
    const list = await read($, workers)
    const failed = await read($, error)
    const name = await read($, selected)
    const rows = Math.max(4, (e.viewport?.rows ?? 24) - 6)

    const open = (worker: string) => async () => {
      await update($, log, () => [])
      await update($, selected, () => worker)
    }
    const back = async () => update($, selected, () => '')

    const worker = list.find(w => w.name === name)
    if (name !== '') {
      const status = statusOf(worker?.state ?? '')
      const lines = await read($, log)
      return (
        <Box flexDirection="column" width="100%">
          <Text bold>{TITLE}</Text>
          <Button onPress={back} hotkey="b">Back to all workers</Button>
          <Box borderStyle="round" borderColor={status.color} paddingX={1} flexDirection="column" width="100%">
            <Text>
              <Text color={status.color}>{status.icon}</Text> <Text bold>{name}</Text> <Text color={status.color}>{status.label}</Text> {worker?.elapsed ?? ''}
            </Text>
            <Text dimColor>{worker?.model ?? ''}</Text>
            <Text>
              <Text color={FILES_COLOR}>{worker?.changed ?? '0'}</Text> <Text dimColor>files changed</Text>   <Text color={CMDS_COLOR}>{worker?.cmds ?? '0'}</Text> <Text dimColor>commands run</Text>   <Text color={TOKENS_COLOR}>{worker?.tokens ?? '-'}</Text> <Text dimColor>tokens</Text>
            </Text>
          </Box>
          {lines.length === 0 && <Text dimColor>Waiting for the log…</Text>}
          {lines.slice(-rows).map(line => (
            <Text wrap="truncate">{line}</Text>
          ))}
        </Box>
      )
    }

    const running = list.filter(w => w.state === 'running').length

    return (
      <Box flexDirection="column" width="100%">
        <Text>
          <Text bold>{TITLE}</Text> <Text dimColor>{running} running, {list.length - running} finished in the last {KEEP_FINISHED_SECONDS / 60} min</Text>
        </Text>
        {failed !== '' && <Text color={STATUS_FAILED.color}>{failed}</Text>}
        {list.length === 0 && <Text dimColor>No workers in this repo. Start one with opencode-workers run.</Text>}
        {list.map(w => {
          const status = statusOf(w.state)
          return (
            <Button key={w.name} plain onPress={open(w.name)} label={`${w.name} ${status.label}`}>
              <Box borderStyle="round" borderColor={status.color} paddingX={1} flexDirection="column" width="100%">
                <Text>
                  <Text color={status.color}>{status.icon}</Text> <Text bold>{w.name}</Text> <Text color={status.color}>{status.label}</Text> {w.elapsed}
                </Text>
                <Text dimColor>{w.model}</Text>
                <Text>
                  <Text color={FILES_COLOR}>{w.changed}</Text> <Text dimColor>files changed</Text>   <Text color={CMDS_COLOR}>{w.cmds}</Text> <Text dimColor>commands run</Text>   <Text color={TOKENS_COLOR}>{w.tokens}</Text> <Text dimColor>tokens</Text>{w.cost !== '' && w.cost !== '0.0000' && <Text dimColor> (${w.cost})</Text>}
                </Text>
                {w.state === 'running' && w.tail.map(line => (
                  <Text dimColor wrap="truncate">{line}</Text>
                ))}
              </Box>
            </Button>
          )
        })}
      </Box>
    )
  })
}
