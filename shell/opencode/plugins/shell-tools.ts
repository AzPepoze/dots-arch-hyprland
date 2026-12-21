import { Plugin } from "@opencode/plugin"
import { execFile } from "node:child_process"
import { realpathSync } from "node:fs"
import { dirname, resolve } from "node:path"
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

// ============================
// Types
// ============================

type ToolArgs = Record<string, unknown>

type ToolSpec = {
  name: string
  description: string
  input: Record<string, unknown>
  needsApproval: boolean
  run: (args: ToolArgs) => Promise<string>
}

// ============================
// Helpers
// ============================

const execFileAsync = promisify(execFile)

function argText(value: unknown): string {
  return String(value ?? "")
}

async function runProcess(file: string, args: string[]): Promise<string> {
  try {
    const { stdout } = await execFileAsync(file, args, { encoding: "utf8" })
    return stdout.trim()
  } catch (error) {
    const failed = error as { stdout?: string; code?: number | string }
    throw new Error(`${(failed.stdout ?? "").trim()}\n[exit code ${failed.code}]`)
  }
}

function runEdsCalendar(args: string[]): Promise<string> {
  return runProcess(PYTHON, [...PYTHON_FLAGS, EDS_SCRIPT, ...args])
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

async function setShellConfig(key: string, value: string): Promise<string> {
  if (!key || !value) throw new Error("Invalid arguments. Must provide `key` and `value`.")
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
      runEdsCalendar(["add-event", "default", argText(args.summary), argText(args.start), argText(args.end)]),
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
    run: (args) =>
      runEdsCalendar(args.due ? ["add-task", argText(args.summary), argText(args.due)] : ["add-task", argText(args.summary)]),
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
    run: (args) => runEdsCalendar(["complete-task", argText(args.source_uid), argText(args.uid)]),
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
            if (spec.needsApproval) {
              await ctx.permission.assert({
                sessionID: context.sessionID,
                agent: context.agent,
                source: { type: "tool", messageID: context.messageID, id: context.id },
                action: spec.name,
                resources: ["*"],
                metadata: input as ToolArgs,
              })
            }
            return { content: await spec.run(input as ToolArgs) }
          },
        })
      })
    })
  },
})
