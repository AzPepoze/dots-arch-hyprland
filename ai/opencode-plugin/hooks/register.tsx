import { atom, read, update } from 'claude-code'
import type { Register } from 'claude-code'

import type { Tools, Worker } from '../types'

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
const FOOTER_KEY = '__today__'
const PROBE_FAILED_TEXT = 'Could not run opencode-workers.'
const KEEP_FINISHED_SECONDS = 600
const STUCK_WARN_S = 60
const STUCK_STOP_S = 300
const BAR_WIDTH = 20
const MS_PER_S = 1000
const SEC_PER_MIN = 60
const PERCENT = 100
const DASH = '-'
const SEP = '   '
const TITLE = 'OpenCode workers'
const ADD_COLOR = '#5FB878'
const DEL_COLOR = '#E5534B'
const WARN_COLOR = '#F0883E'
const STUCK_COLOR = '#E5534B'
const SPEED_COLOR = '#E5C07B'
const GRAY_COLOR = '#8A8F98'
const BLUE_COLOR = '#5DADE2'
const CYAN_COLOR = '#56B6C2'
const GREEN_COLOR = '#5FB878'
const PURPLE_COLOR = '#B48EAD'

type Status = { icon: string; color: string; label: string }

const STATUS_RUNNING: Status = { icon: '◐', color: '#E0A526', label: 'running' }
const STATUS_DONE: Status = { icon: '✔', color: '#5FB878', label: 'done' }
const STATUS_STOPPED: Status = { icon: '■', color: '#8A8F98', label: 'stopped' }
const STATUS_FAILED: Status = { icon: '✘', color: '#E5534B', label: 'failed' }

type Category = 'READ' | 'GREP' | 'GLOB' | 'EDIT' | 'WRITE' | 'SHELL' | 'THINK' | 'OTHER'
type CategoryStyle = { label: string; color: string | null; italic: boolean }

const CATEGORY_STYLE: Record<Category, CategoryStyle> = {
  READ: { label: 'READ ', color: BLUE_COLOR, italic: false },
  GREP: { label: 'GREP ', color: CYAN_COLOR, italic: false },
  GLOB: { label: 'GLOB ', color: CYAN_COLOR, italic: false },
  EDIT: { label: 'EDIT ', color: GREEN_COLOR, italic: false },
  WRITE: { label: 'WRITE', color: GREEN_COLOR, italic: false },
  SHELL: { label: 'SHELL', color: PURPLE_COLOR, italic: false },
  THINK: { label: 'THINK', color: GRAY_COLOR, italic: true },
  OTHER: { label: '     ', color: null, italic: false },
}

// Log text rules, first match wins. Thinking is prose: a capitalised word followed by more text.
const LOG_RULES: Array<[RegExp, Category]> = [
  [/^→ Read\b/, 'READ'],
  [/^✱ Grep\b/, 'GREP'],
  [/^✱ Glob\b/, 'GLOB'],
  [/^← Edit\b/, 'EDIT'],
  [/^← Write\b/, 'WRITE'],
  [/^\$ /, 'SHELL'],
  [/^[A-Z][a-z]+ \S/, 'THINK'],
]

const TOOL_CATEGORY: Partial<Record<string, Category>> = {
  read: 'READ',
  grep: 'GREP',
  glob: 'GLOB',
  edit: 'EDIT',
  write: 'WRITE',
  shell: 'SHELL',
}
const TOOL_ORDER = Object.keys(TOOL_CATEGORY)

const FILTER_ALL = 'all'
const FILTER_ORDER = [FILTER_ALL, 'read', 'edit', 'shell']
const FILTER_CATEGORIES: Record<string, Category[]> = {
  read: ['READ'],
  edit: ['EDIT', 'WRITE'],
  shell: ['SHELL'],
}

type TimeKey = 'think' | 'tool' | 'wait'
const TIME_SEGMENTS: Array<{ key: TimeKey; char: string; color: string }> = [
  { key: 'think', char: '█', color: BLUE_COLOR },
  { key: 'tool', char: '▒', color: PURPLE_COLOR },
  { key: 'wait', char: '░', color: GRAY_COLOR },
]

type Health = 'ok' | 'warn' | 'stuck'
const HEALTH_COLOR: Record<Exclude<Health, 'ok'>, string> = { warn: WARN_COLOR, stuck: STUCK_COLOR }

const STATUS_PROBE = `
repos=$(opencode-workers repos 2>/dev/null) || exit 1
while IFS= read -r repo; do
  [ -n "$repo" ] || continue
  export OPENCODE_WORKERS_REPO="$repo"
  root=$(opencode-workers root 2>/dev/null) || continue
  for start in "$root"/*.start; do
    [ -f "$start" ] || continue
    name=$(basename "$start" .start)
    if [ -f "$root/$name.done" ]; then
      age=$(( $(date +%s) - $(stat -c %Y "$root/$name.done") ))
      [ "$age" -gt ${KEEP_FINISHED_SECONDS} ] && continue
    fi
    stats=$(opencode-workers stats-json "$name" 2>/dev/null) || continue
    tail=$(tail -n ${CARD_TAIL_LINES} "$root/$name.log" 2>/dev/null | cut -c1-${LINE_WIDTH} | tr '\\n' '${FIELD_SEP}')
    printf '%s\\t%s\\t%s\\n' "$repo" "$stats" "$tail"
  done
done <<< "$repos"
printf '${FOOTER_KEY}\\t%s\\n' "$(opencode-workers today 2>/dev/null)"
`

const LOG_PROBE = `
root=$(opencode-workers root 2>/dev/null) || exit 1
tail -n ${LOG_LINES} "$root/$1.log" 2>/dev/null | cut -c1-${LINE_WIDTH}
`
const STOP_COMMAND = 'opencode-workers stop "$1"'

// ============================
// State
// ============================

const workers = atom({ plugin: 'opencode', key: 'workers' } as const, [], { shape: 'workers-5' })
const error = atom({ plugin: 'opencode', key: 'error' } as const, '')
const selected = atom({ plugin: 'opencode', key: 'selected' } as const, '')
const log = atom({ plugin: 'opencode', key: 'log' } as const, [])
const today = atom({ plugin: 'opencode', key: 'today' } as const, 0)
const stopTarget = atom({ plugin: 'opencode', key: 'stopTarget' } as const, '')
const logFilter = atom({ plugin: 'opencode', key: 'logFilter' } as const, FILTER_ALL)

// ============================
// Helpers
// ============================

function clean(text: string): string {
  return text.replace(ANSI, '')
}

function toNumber(raw: string): number | null {
  if (raw === DASH || raw === '') return null
  const value = Number(raw)
  return Number.isFinite(value) ? value : null
}

function parseTools(raw: string): Tools {
  if (raw === DASH || raw === '') return {}
  return Object.fromEntries(
    raw.split(';').map(pair => {
      const [name = '', count = '0'] = pair.split('=')
      return [name, Number(count)]
    }),
  )
}

function parseLine(line: string): Worker {
  const [
    repo = '', name = '', backend = '', model = '', state = '', elapsed = '', idle = '', effort = '', tools = '',
    files = '', added = '', removed = '', tokens = '', cost = '', out = '', think = '', wait = '', turns = '', toolMs = '',
    tail = '',
  ] = line.split('\t')
  return {
    repo,
    id: `${repo}:${name}`,
    name,
    backend,
    model,
    state,
    elapsedS: toNumber(elapsed),
    idleS: toNumber(idle),
    effort,
    tools: parseTools(tools),
    diff: { files: toNumber(files), added: toNumber(added), removed: toNumber(removed) },
    tokens: formatTokens(tokens),
    cost,
    outTokens: toNumber(out),
    thinkMs: toNumber(think),
    waitMs: toNumber(wait),
    turns: toNumber(turns),
    toolMs: toNumber(toolMs),
    tail: clean(tail).split(FIELD_SEP).filter(Boolean),
  }
}

function parse(text: string): Worker[] {
  return text
    .split('\n')
    .filter(line => line.trim() !== '' && !line.startsWith(FOOTER_KEY))
    .map(parseLine)
    .filter(w => w.name !== '')
    .sort(byRunningFirst)
}

function todayRuns(text: string): number {
  const row = text.split('\n').find(line => line.startsWith(`${FOOTER_KEY}\t`))
  return row ? Number(row.split('\t')[1]) || 0 : 0
}

function byRunningFirst(a: Worker, b: Worker): number {
  return Number(b.state === 'running') - Number(a.state === 'running')
}

function formatTokens(raw: string): string {
  const count = Number(raw)
  if (!Number.isFinite(count) || raw === '' || raw === DASH) return DASH
  if (count >= 1_000_000) return `${(count / 1_000_000).toFixed(1)}M`
  if (count >= 1_000) return `${(count / 1_000).toFixed(1)}k`
  return String(count)
}

function formatDuration(seconds: number | null): string {
  if (seconds === null) return DASH
  const minutes = Math.floor(seconds / SEC_PER_MIN)
  if (minutes === 0) return `${seconds}s`
  return `${minutes}m${String(seconds % SEC_PER_MIN).padStart(2, '0')}s`
}

function plural(count: number, one: string, many: string): string {
  return count === 1 ? one : many
}

function joinParts(parts: Array<string | null>, sep = SEP): string {
  return parts.filter((part): part is string => part !== null && part !== '').join(sep)
}

function known(value: string): string | null {
  return value === '' || value === DASH ? null : value
}

function numText(value: number | null): string {
  return value === null ? DASH : String(value)
}

function shortModel(model: string): string {
  const id = model.split('/').pop() ?? ''
  return id.split('#')[0]
}

function repoName(repo: string): string {
  return repo.split(/[\\/]/).filter(Boolean).pop() ?? repo
}

function metaText(w: Worker): string {
  return joinParts([repoName(w.repo), w.backend, shortModel(w.model), known(w.effort) && `effort ${w.effort}`], ' · ')
}

function costText(cost: string): string | null {
  const value = Number(cost)
  if (cost === '' || cost === DASH || !Number.isFinite(value) || value === 0) return null
  return `$${cost}`
}

function tokensPerSec(w: Worker): number | null {
  if (w.outTokens === null || w.thinkMs === null || w.thinkMs <= 0) return null
  return Math.round(w.outTokens / (w.thinkMs / MS_PER_S))
}

function ttftText(w: Worker): string | null {
  if (w.waitMs === null || !w.turns) return null
  return `${((w.waitMs / w.turns) / MS_PER_S).toFixed(1)}s`
}

function speedText(w: Worker): string {
  const tps = tokensPerSec(w)
  const ttft = ttftText(w)
  const parts = joinParts([
    tps === null ? null : `${tps} tok/s`,
    ttft === null ? null : `ttft ${ttft}`,
    w.tokens === DASH ? null : `${w.tokens} tok`,
    costText(w.cost),
  ])
  return parts === '' ? '' : `⚡ ${parts}`
}

function timeMs(w: Worker, key: TimeKey): number | null {
  if (key === 'think') return w.thinkMs
  if (key === 'tool') return w.toolMs
  return w.waitMs
}

type BarSegment = { key: TimeKey; char: string; color: string; cells: number; pct: number }

// Share of think, tool and wait time, drawn in BAR_WIDTH cells; empty when there is no time to split.
function timeBar(w: Worker): BarSegment[] {
  const parts = TIME_SEGMENTS.map(seg => ({ ...seg, ms: timeMs(w, seg.key) ?? 0 }))
  const total = parts.reduce((sum, part) => sum + part.ms, 0)
  if (total === 0) return []
  const cells = parts.map(part => Math.round((part.ms / total) * BAR_WIDTH))
  const last = cells.length - 1
  cells[last] = Math.max(0, BAR_WIDTH - cells.slice(0, last).reduce((sum, c) => sum + c, 0))
  return parts.map((part, i) => ({
    key: part.key,
    char: part.char,
    color: part.color,
    cells: cells[i],
    pct: Math.round((part.ms / total) * PERCENT),
  }))
}

type ToolSegment = { name: string; count: number; color: string | null }

function toolRank(name: string): number {
  const index = TOOL_ORDER.indexOf(name)
  return index === -1 ? TOOL_ORDER.length : index
}

function toolSegments(tools: Tools): ToolSegment[] {
  return Object.keys(tools)
    .filter(name => tools[name] > 0)
    .sort((a, b) => toolRank(a) - toolRank(b) || a.localeCompare(b))
    .map(name => {
      const category = TOOL_CATEGORY[name]
      return { name, count: tools[name], color: category ? CATEGORY_STYLE[category].color : null }
    })
}

function statusOf(state: string): Status {
  if (state === 'running') return STATUS_RUNNING
  if (state === 'done rc=0') return STATUS_DONE
  if (state === 'done rc=143') return STATUS_STOPPED
  return STATUS_FAILED
}

function healthOf(w: Worker): Health {
  if (w.state !== 'running' || w.idleS === null) return 'ok'
  if (w.idleS >= STUCK_STOP_S) return 'stuck'
  if (w.idleS >= STUCK_WARN_S) return 'warn'
  return 'ok'
}

function borderOf(w: Worker): string {
  const health = healthOf(w)
  return health === 'ok' ? statusOf(w.state).color : HEALTH_COLOR[health]
}

function classify(line: string): Category {
  const rule = LOG_RULES.find(([pattern]) => pattern.test(line))
  return rule ? rule[1] : 'OTHER'
}

function filterLines(lines: string[], filter: string): string[] {
  const keep = FILTER_CATEGORIES[filter]
  return keep ? lines.filter(line => keep.includes(classify(line))) : lines
}

function nextFilter(current: string): string {
  return FILTER_ORDER[(FILTER_ORDER.indexOf(current) + 1) % FILTER_ORDER.length]
}

// ============================
// Main logic
// ============================

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await $.command.register({ name: 'opencode', description: 'Show OpenCode workers in a pane' })
    const cwd = await $.session.cwd()
    let polling = false
    async function pollWorkers() {
      if (polling) return
      polling = true
      try {
        const ran = await $.process.run(['bash', '-c', STATUS_PROBE], { cwd })
        const ok = ran.exitCode === 0
        const list = ok ? parse(ran.stdout) : []
        await update($, workers, () => list)
        await update($, today, () => (ok ? todayRuns(ran.stdout) : 0))
        await update($, error, () => (ok ? '' : PROBE_FAILED_TEXT))
        const id = await read($, selected)
        if (id === '') return
        const worker = list.find(w => w.id === id)
        if (!worker) {
          await update($, log, () => [])
          return
        }
        const tailed = await $.process.run(['bash', '-c', LOG_PROBE, 'log', worker.name], { cwd: worker.repo })
        await update($, log, () => clean(tailed.stdout).split('\n').filter(line => line !== ''))
      } finally {
        polling = false
      }
    }
    $.clock.every(POLL_MS, pollWorkers)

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
    const selectedId = await read($, selected)
    const stopping = await read($, stopTarget)
    const filterNow = await read($, logFilter)
    const todayCount = await read($, today)
    const rows = Math.max(4, (e.viewport?.rows ?? 24) - 6)

    const open = (worker: string) => async () => {
      await update($, log, () => [])
      await update($, selected, () => worker)
    }
    const back = async () => update($, selected, () => '')
    const askStop = (worker: string) => async () => update($, stopTarget, () => worker)
    const cancelStop = async () => update($, stopTarget, () => '')
    const confirmStop = async () => {
      const target = list.find(w => w.id === stopping)
      if (target) {
        await $.process.run(['bash', '-c', STOP_COMMAND, 'stop', target.name], { cwd: target.repo })
      }
      await update($, stopTarget, () => '')
    }
    const cycleFilter = async () => update($, logFilter, () => nextFilter(filterNow))

    const renderHeader = (w: Worker) => {
      const status = statusOf(w.state)
      return (
        <Text>
          <Text color={status.color}>{status.icon}</Text> <Text bold>{w.name}</Text> <Text color={status.color}>{status.label}</Text> <Text dimColor>{formatDuration(w.elapsedS)}</Text>
        </Text>
      )
    }

    const renderTools = (w: Worker) => (
      <Text>
        <Text dimColor>▸ </Text>
        {toolSegments(w.tools).map(seg => (
          <Text key={seg.name}>
            <Text color={seg.color ?? undefined}>{seg.count}</Text> <Text dimColor>{seg.name}</Text>{SEP}
          </Text>
        ))}
      </Text>
    )

    const renderDiff = (w: Worker) => (
      <Text>
        <Text dimColor>± {numText(w.diff.files)} files</Text>{SEP}
        <Text color={ADD_COLOR}>+{numText(w.diff.added)}</Text> <Text color={DEL_COLOR}>−{numText(w.diff.removed)}</Text>
      </Text>
    )

    const renderBar = (segments: BarSegment[]) => (
      <Text>
        {segments.map(seg => (
          <Text key={seg.key} color={seg.color}>{seg.char.repeat(seg.cells)}</Text>
        ))}
        {'  '}
        {segments.map(seg => (
          <Text key={seg.key} dimColor>{seg.key} {seg.pct}%{'  '}</Text>
        ))}
      </Text>
    )

    const renderWarn = (w: Worker) => {
      const health = healthOf(w)
      if (health === 'ok') return null
      return <Text color={HEALTH_COLOR[health]}>⚠ no output for {formatDuration(w.idleS)}, maybe stuck</Text>
    }

    const renderBody = (w: Worker) => {
      const speed = speedText(w)
      const segments = timeBar(w)
      return (
        <Box flexDirection="column">
          {renderHeader(w)}
          <Text dimColor>{metaText(w)}</Text>
          {toolSegments(w.tools).length > 0 && renderTools(w)}
          {w.diff.files !== null && renderDiff(w)}
          {speed !== '' && <Text color={SPEED_COLOR}>{speed}</Text>}
          {segments.length > 0 && renderBar(segments)}
          {renderWarn(w)}
        </Box>
      )
    }

    const renderConfirm = (target: string) => {
      if (target === '') return null
      const worker = list.find(w => w.id === target)
      const label = worker ? worker.name : target
      return (
        <Box>
          <Text color={STUCK_COLOR}>⚠ stop {label}? </Text>
          <Button onPress={confirmStop} hotkey="y">[y] yes</Button>
          <Button onPress={cancelStop} hotkey="n">[n] no</Button>
        </Box>
      )
    }

    const logRow = (line: string, index: number) => {
      const style = CATEGORY_STYLE[classify(line)]
      return (
        <Text key={index} color={style.color ?? undefined} dimColor={style.color === null} italic={style.italic} wrap="truncate">
          {style.label} {line}
        </Text>
      )
    }

    if (selectedId !== '') {
      const worker = list.find(w => w.id === selectedId)
      const lines = await read($, log)
      const visible = filterLines(lines, filterNow)
      return (
        <Box flexDirection="column" width="100%">
          <Text bold>{TITLE}</Text>
          {renderConfirm(stopping)}
          <Button onPress={back} hotkey="b">Back to all workers</Button>
          <Box borderStyle="round" borderColor={worker ? borderOf(worker) : STATUS_FAILED.color} paddingX={1} flexDirection="column" width="100%">
            {worker ? renderBody(worker) : <Text dimColor>Worker not found.</Text>}
          </Box>
          {worker?.state === 'running' && <Button onPress={askStop(selectedId)} hotkey="s">stop</Button>}
          <Button onPress={cycleFilter} hotkey="f">{`[f] filter: ${filterNow}`}</Button>
          {lines.length === 0 && <Text dimColor>Waiting for the log…</Text>}
          {lines.length > 0 && visible.length === 0 && <Text dimColor>No lines match this filter.</Text>}
          {visible.slice(-rows).map((line, index) => logRow(line, index))}
        </Box>
      )
    }

    if (failed !== '') return <Text dimColor>{failed}</Text>

    const running = list.filter(w => w.state === 'running').length
    const firstStuck = list.find(w => healthOf(w) === 'stuck')?.id ?? ''

    return (
      <Box flexDirection="column" width="100%">
        <Text bold>{TITLE}</Text>
        {renderConfirm(stopping)}
        {list.length === 0 && <Text dimColor>No workers here. Start one with opencode-workers run.</Text>}
        {list.map(w => (
          <Box key={w.id} flexDirection="column" width="100%">
            <Button plain onPress={open(w.id)} label={`${w.name} ${statusOf(w.state).label}`}>
              <Box borderStyle="round" borderColor={borderOf(w)} paddingX={1} flexDirection="column" width="100%">
                {renderBody(w)}
                {w.state === 'running' && w.tail.map((line, index) => (
                  <Text key={index} dimColor wrap="truncate">› {line}</Text>
                ))}
              </Box>
            </Button>
            {healthOf(w) === 'stuck' && (
              <Button onPress={askStop(w.id)} hotkey={w.id === firstStuck ? 's' : undefined}>stop</Button>
            )}
          </Box>
        ))}
        <Text dimColor>
          {joinParts([
            `${list.length} ${plural(list.length, 'worker', 'workers')}`,
            `${running} running`,
            `today ${todayCount} ${plural(todayCount, 'run', 'runs')}`,
          ], ' · ')}
        </Text>
      </Box>
    )
  })
}
