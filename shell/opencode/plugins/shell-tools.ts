import { Plugin } from "@opencode/plugin"
import { execFile } from "node:child_process"
import { realpathSync } from "node:fs"
import { homedir } from "node:os"
import { dirname, join, resolve } from "node:path"
import { fileURLToPath } from "node:url"
import { promisify } from "node:util"

// ============================
// Config
// ============================

const PYTHON = "python3"
const PYTHON_FLAGS = ["-I"]
// The plugin file is a symlink into the server folder, so resolve its real location first.
const PLUGIN_DIR = dirname(realpathSync(fileURLToPath(import.meta.url)))
const EDS_SCRIPT = resolve(PLUGIN_DIR, "../../scripts/calendar/eds_calendar.py")
const QS = "qs"
const QS_SHELL_PID_VARIABLE = "QS_SHELL_PID"
const QS_NAMED_SHELL_ARGS = ["-c", "shell", "ipc", "call", "shellConfig"]
const NO_ARGUMENTS = { type: "object", properties: {} }
const PROCESS_TIMEOUT_MS = 60 * 1000
// Same text as REPEATING_REFUSAL in scripts/calendar/eds_calendar.py.
const REPEATING_REFUSAL = "Repeating events cannot be changed here. Use Google Calendar to change it."
const DRY_RUN_FLAG = "--dry-run"
const JOURNAL_FLAG = "--journal"
const EXPECT_FLAG = "--expect"
// Same file the shell's undo bar reads (services/AiUndo.qml).
const UNDO_JOURNAL = join(process.env.XDG_STATE_HOME || join(homedir(), ".local", "state"), "quickshell", "ai-undo.json")

// ============================
// Types
// ============================

type ToolArgs = Record<string, unknown>

type ProcessOutput = { stdout: string; warnings: string }

type ToolSpec = {
  name: string
  description: string
  input: Record<string, unknown>
  needsApproval: boolean
  // Rejects a bad request before anything is read or asked.
  check?: (args: ToolArgs) => void
  // Reads the item before the user is asked, so the approval card shows what is really there.
  describe?: (args: ToolArgs) => Promise<ToolArgs>
  run: (args: ToolArgs, current?: ToolArgs) => Promise<string>
}

// ============================
// Helpers
// ============================

const execFileAsync = promisify(execFile)

function argText(value: unknown): string {
  return String(value ?? "")
}

function parseJsonObject(text: string): Record<string, unknown> {
  return JSON.parse(text) as Record<string, unknown>
}

async function currentEvent(args: ToolArgs): Promise<Record<string, unknown>> {
  const event = await readEdsJson(["get-event", argText(args.source_uid), argText(args.uid)])
  if (event.repeats === true) throw new Error(REPEATING_REFUSAL)
  return event
}

async function currentTask(args: ToolArgs): Promise<Record<string, unknown>> {
  return readEdsJson(["get-task", argText(args.source_uid), argText(args.uid)])
}

function requireArgs(spec: ToolSpec, args: ToolArgs): void {
  const required = (spec.input.required as string[] | undefined) ?? []
  const missing = required.find((name) => args[name] === undefined || args[name] === "")
  if (missing !== undefined) throw new Error(`Missing argument: ${missing}. Give a value for ${missing} and try again.`)
}

async function currentItem(spec: ToolSpec, args: ToolArgs): Promise<ToolArgs | undefined> {
  if (!spec.describe) return undefined
  return spec.describe(args)
}

function withCurrent(args: ToolArgs, current: ToolArgs | undefined): ToolArgs {
  if (current === undefined) return args
  return { ...args, current }
}

// Only the fields the AI gave are sent, so the script leaves every other field as it is.
function eventChanges(args: ToolArgs): string {
  const changes: Record<string, string> = {}
  for (const key of ["summary", "start", "end"]) {
    if (args[key] !== undefined) changes[key] = argText(args[key])
  }
  return JSON.stringify(changes)
}

function taskChanges(args: ToolArgs): string {
  const changes: Record<string, string | boolean> = {}
  if (args.summary !== undefined) changes.summary = argText(args.summary)
  if (args.due !== undefined) changes.due = argText(args.due)
  if (args.done !== undefined) changes.done = args.done === true
  return JSON.stringify(changes)
}

function journalArgs(): string[] {
  return [JOURNAL_FLAG, UNDO_JOURNAL]
}

// The revision of the item as it was read before the approval; the script refuses if it changed since.
function expectArgs(current: ToolArgs | undefined): string[] {
  if (current === undefined) throw new Error("The item was not read before the change. Read it again, then try again.")
  return [EXPECT_FLAG, argText(current.revision)]
}

function dueArgs(args: ToolArgs): string[] {
  return args.due ? [argText(args.due)] : []
}

function checkEventChange(args: ToolArgs): void {
  const given = ["summary", "start", "end"].filter((key) => args[key] !== undefined)
  if (given.length === 0) throw new Error("Give at least one of summary, start or end to change.")
  if ((args.start === undefined) !== (args.end === undefined)) throw new Error("Give start and end together.")
}

function checkTaskChange(args: ToolArgs): void {
  const given = ["summary", "due", "done"].filter((key) => args[key] !== undefined)
  if (given.length === 0) throw new Error("Give at least one of summary, due or done to change.")
  if (args.done !== undefined && typeof args.done !== "boolean") throw new Error("done must be true or false.")
}

// Runs the change as a dry run too, so a bad date fails before the approval card.
async function currentEventChange(args: ToolArgs): Promise<ToolArgs> {
  const current = await currentEvent(args)
  await runEdsCalendar(["update-event", argText(args.source_uid), argText(args.uid), eventChanges(args), DRY_RUN_FLAG])
  return current
}

async function currentTaskChange(args: ToolArgs): Promise<ToolArgs> {
  const current = await currentTask(args)
  await runEdsCalendar(["update-task", argText(args.source_uid), argText(args.uid), taskChanges(args), DRY_RUN_FLAG])
  return current
}

// A script or shell-config reply of the form {"error": "..."} is a failure, whatever its exit code.
function errorReply(text: string): string | undefined {
  try {
    const reply = parseJsonObject(text)
    return typeof reply.error === "string" ? reply.error : undefined
  } catch {
    return undefined
  }
}

function failedProcess(file: string, error: unknown): Error {
  const failed = error as { stdout?: string; stderr?: string; code?: number | string; signal?: string | null; killed?: boolean }
  const stdout = (failed.stdout ?? "").trim()
  const reply = errorReply(stdout)
  if (reply !== undefined) return new Error(reply)
  if (failed.code === "ENOENT") return new Error(`${file} was not found on PATH. Install it or fix PATH, then try again.`)
  if (failed.killed) return new Error(`${file} did not finish within ${PROCESS_TIMEOUT_MS / 1000} seconds and was stopped. Try again.`)
  if (failed.signal) return new Error(`${file} was stopped by signal ${failed.signal}. Try again.`)
  const detail = (failed.stderr ?? "").trim() || stdout || "no output"
  return new Error(`${file} exited with code ${failed.code}. Check the detail, fix it, then try again. (detail: ${detail})`)
}

async function execProcess(file: string, args: string[]): Promise<ProcessOutput> {
  let output: { stdout: string; stderr: string }
  try {
    output = await execFileAsync(file, args, { encoding: "utf8", timeout: PROCESS_TIMEOUT_MS })
  } catch (error) {
    throw failedProcess(file, error)
  }
  const stdout = output.stdout.trim()
  const reply = errorReply(stdout)
  if (reply !== undefined) throw new Error(reply)
  return { stdout, warnings: output.stderr.trim() }
}

// Warnings follow the output on their own lines, so the output stays whole for the AI.
function withWarnings(output: ProcessOutput): string {
  if (output.warnings === "") return output.stdout
  return `${output.stdout}\nWarnings:\n${output.warnings}`
}

async function runProcess(file: string, args: string[]): Promise<string> {
  return withWarnings(await execProcess(file, args))
}

function execEdsCalendar(args: string[]): Promise<ProcessOutput> {
  return execProcess(PYTHON, [...PYTHON_FLAGS, EDS_SCRIPT, ...args])
}

async function runEdsCalendar(args: string[]): Promise<string> {
  return withWarnings(await execEdsCalendar(args))
}

// Reads the JSON reply alone, so warnings on stderr cannot break the parse.
async function readEdsJson(args: string[]): Promise<Record<string, unknown>> {
  return parseJsonObject((await execEdsCalendar(args)).stdout)
}

// The shell that started this server passes its pid; without it, fall back to the shell named `shell`.
function shellConfigArgs(): string[] {
  const pid = process.env[QS_SHELL_PID_VARIABLE]
  if (pid) return ["ipc", "--pid", pid, "call", "shellConfig"]
  return QS_NAMED_SHELL_ARGS
}

function runShellConfig(args: string[]): Promise<string> {
  return runProcess(QS, [...shellConfigArgs(), ...args])
}

function setShellConfig(key: string, value: string): Promise<string> {
  return runShellConfig(["set", key, value])
}

// ============================
// Main logic
// ============================

const calendarTools: ToolSpec[] = [
  {
    name: "calendar_events",
    description: "List calendar events between two days, inclusive.",
    input: {
      type: "object",
      properties: {
        from: { type: "string", description: "First day, YYYY-MM-DD" },
        to: { type: "string", description: "Last day, YYYY-MM-DD" },
      },
      required: ["from", "to"],
    },
    needsApproval: false,
    run: (args) => runEdsCalendar(["events", argText(args.from), argText(args.to)]),
  },
  {
    name: "tasks_list",
    description: "List all Google Tasks, with their done state and due day.",
    input: NO_ARGUMENTS,
    needsApproval: false,
    run: () => runEdsCalendar(["tasks"]),
  },
  {
    name: "calendar_add_event",
    description: "Add an event to the calendar. The user must approve it first.",
    input: {
      type: "object",
      properties: {
        summary: { type: "string", description: "Event title" },
        start: { type: "string", description: "Start as ISO date-time, e.g. 2030-01-15T09:00:00" },
        end: { type: "string", description: "End as ISO date-time, after start" },
      },
      required: ["summary", "start", "end"],
    },
    needsApproval: true,
    run: (args) =>
      runEdsCalendar(["add-event", "default", argText(args.summary), argText(args.start), argText(args.end), ...journalArgs()]),
  },
  {
    name: "tasks_add",
    description: "Add a Google Task. The user must approve it first.",
    input: {
      type: "object",
      properties: {
        summary: { type: "string", description: "Task title" },
        due: { type: "string", description: "Optional due day, YYYY-MM-DD" },
      },
      required: ["summary"],
    },
    needsApproval: true,
    run: (args) => runEdsCalendar(["add-task", argText(args.summary), ...dueArgs(args), ...journalArgs()]),
  },
  {
    name: "tasks_complete",
    description: "Mark a Google Task as done. Use source_uid and uid from tasks_list. The user must approve it first.",
    input: {
      type: "object",
      properties: {
        source_uid: { type: "string", description: "source_uid of the task" },
        uid: { type: "string", description: "uid of the task" },
      },
      required: ["source_uid", "uid"],
    },
    needsApproval: true,
    describe: currentTask,
    run: (args, current) =>
      runEdsCalendar(["complete-task", argText(args.source_uid), argText(args.uid), ...expectArgs(current), ...journalArgs()]),
  },
  {
    name: "calendar_update_event",
    description:
      "Change an event's title, start or end. Use source_uid and uid from calendar_events. Give start and end together. Repeating events cannot be changed here. The user must approve it first.",
    input: {
      type: "object",
      properties: {
        source_uid: { type: "string", description: "source_uid of the event" },
        uid: { type: "string", description: "uid of the event" },
        summary: { type: "string", description: "New event title" },
        start: { type: "string", description: "New start as ISO date-time, e.g. 2030-01-15T09:00:00" },
        end: { type: "string", description: "New end as ISO date-time, after start" },
      },
      required: ["source_uid", "uid"],
    },
    needsApproval: true,
    check: checkEventChange,
    describe: currentEventChange,
    run: (args, current) =>
      runEdsCalendar(["update-event", argText(args.source_uid), argText(args.uid), eventChanges(args), ...expectArgs(current), ...journalArgs()]),
  },
  {
    name: "calendar_delete_event",
    description:
      "Delete an event. Use source_uid and uid from calendar_events. Repeating events cannot be deleted here. The user must approve it first.",
    input: {
      type: "object",
      properties: {
        source_uid: { type: "string", description: "source_uid of the event" },
        uid: { type: "string", description: "uid of the event" },
      },
      required: ["source_uid", "uid"],
    },
    needsApproval: true,
    describe: currentEvent,
    run: (args, current) =>
      runEdsCalendar(["delete-event", argText(args.source_uid), argText(args.uid), ...expectArgs(current), ...journalArgs()]),
  },
  {
    name: "tasks_update",
    description:
      "Change a Google Task's title, due day or done state. Use source_uid and uid from tasks_list. Give only the fields to change. An empty due removes the due day. The user must approve it first.",
    input: {
      type: "object",
      properties: {
        source_uid: { type: "string", description: "source_uid of the task" },
        uid: { type: "string", description: "uid of the task" },
        summary: { type: "string", description: "New task title" },
        due: { type: "string", description: "New due day, YYYY-MM-DD, or an empty string to remove it" },
        done: { type: "boolean", description: "true to mark the task done, false to mark it not done" },
      },
      required: ["source_uid", "uid"],
    },
    needsApproval: true,
    check: checkTaskChange,
    describe: currentTaskChange,
    run: (args, current) =>
      runEdsCalendar(["update-task", argText(args.source_uid), argText(args.uid), taskChanges(args), ...expectArgs(current), ...journalArgs()]),
  },
  {
    name: "tasks_delete",
    description: "Delete a Google Task. Use source_uid and uid from tasks_list. The user must approve it first.",
    input: {
      type: "object",
      properties: {
        source_uid: { type: "string", description: "source_uid of the task" },
        uid: { type: "string", description: "uid of the task" },
      },
      required: ["source_uid", "uid"],
    },
    needsApproval: true,
    describe: currentTask,
    run: (args, current) =>
      runEdsCalendar(["delete-task", argText(args.source_uid), argText(args.uid), ...expectArgs(current), ...journalArgs()]),
  },
]

const shellConfigTools: ToolSpec[] = [
  {
    name: "get_shell_config",
    description: "Get one value from the desktop shell config by dotted key, e.g. `bar.borderless`, as JSON.",
    input: {
      type: "object",
      properties: {
        key: { type: "string", description: "Dotted config key, e.g. `bar.borderless`" },
      },
      required: ["key"],
    },
    needsApproval: false,
    run: (args) => runShellConfig(["get", argText(args.key)]),
  },
  {
    name: "set_shell_config",
    description:
      "Set a field in the desktop graphical shell config file. Must only be used after `get_shell_config`. The user must approve it first.",
    input: {
      type: "object",
      properties: {
        key: { type: "string", description: "The key to set, e.g. `bar.borderless`. MUST NOT BE GUESSED, use `get_shell_config` to see what keys are available before setting." },
        value: { type: "string", description: "The value to set, e.g. `true`" },
      },
      required: ["key", "value"],
    },
    needsApproval: true,
    run: (args) => setShellConfig(argText(args.key), argText(args.value)),
  },
]

export default Plugin.define({
  id: "shell-tools",
  async setup(ctx) {
    const tools = [...calendarTools, ...shellConfigTools]
    await ctx.tool.transform((editor) => {
      tools.forEach((spec) => {
        editor.add({
          name: spec.name,
          description: spec.description,
          input: spec.input,
          execute: async (input, context) => {
            const args = input as ToolArgs
            requireArgs(spec, args)
            spec.check?.(args)
            const current = await currentItem(spec, args)
            if (spec.needsApproval) {
              await ctx.permission.assert({
                sessionID: context.sessionID,
                agent: context.agent,
                source: { type: "tool", messageID: context.messageID, id: context.id },
                action: spec.name,
                resources: ["*"],
                metadata: withCurrent(args, current),
              })
            }
            return { content: await spec.run(args, current) }
          },
        })
      })
    })
  },
})
