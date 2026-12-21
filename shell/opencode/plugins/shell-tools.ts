import { Plugin } from "@opencode/plugin"
import { execFile } from "node:child_process"
import { homedir } from "node:os"
import { join } from "node:path"
import { promisify } from "node:util"

// ============================
// Config
// ============================

const PYTHON = "python3"
const PYTHON_FLAGS = ["-I"]
const EDS_SCRIPT = join(homedir(), ".config/quickshell/shell/scripts/calendar/eds_calendar.py")
const NO_ARGUMENTS = { type: "object", properties: {} }

// ============================
// Types
// ============================

type ToolSpec = {
  name: string
  description: string
  input: Record<string, unknown>
  needsApproval: boolean
  buildArgs: (args: Record<string, unknown>) => string[]
}

// ============================
// Helpers
// ============================

const execFileAsync = promisify(execFile)

function argText(value: unknown): string {
  return String(value ?? "")
}

async function runEdsCalendar(args: string[]): Promise<string> {
  try {
    const { stdout } = await execFileAsync(PYTHON, [...PYTHON_FLAGS, EDS_SCRIPT, ...args], { encoding: "utf8" })
    return stdout.trim()
  } catch (error) {
    const failed = error as { stdout?: string; code?: number | string }
    throw new Error(`${(failed.stdout ?? "").trim()}\n[exit code ${failed.code}]`)
  }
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
    buildArgs: (args) => ["events", argText(args.from), argText(args.to)],
  },
  {
    name: "tasks_list",
    description: "List all Google Tasks, with their done state and due day.",
    input: NO_ARGUMENTS,
    needsApproval: false,
    buildArgs: () => ["tasks"],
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
    buildArgs: (args) => ["add-event", "default", argText(args.summary), argText(args.start), argText(args.end)],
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
    buildArgs: (args) => (args.due ? ["add-task", argText(args.summary), argText(args.due)] : ["add-task", argText(args.summary)]),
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
    buildArgs: (args) => ["complete-task", argText(args.source_uid), argText(args.uid)],
  },
]

export default Plugin.define({
  id: "shell-tools",
  async setup(ctx) {
    await ctx.tool.transform((editor) => {
      calendarTools.forEach((spec) => {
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
                metadata: input as Record<string, unknown>,
              })
            }
            return { content: await runEdsCalendar(spec.buildArgs(input as Record<string, unknown>)) }
          },
        })
      })
    })
  },
})
