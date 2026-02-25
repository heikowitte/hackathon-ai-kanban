# AI Kanban — Technical Concept (Swift + SwiftUI + SwiftData)

## Purpose
A macOS app where users create tasks for an AI agent. Each task runs in a board-linked folder and moves through a fixed workflow with two human checkpoints: feedback and review.

---

## Workflow

### Columns (fixed order)
1. To Do
2. Needs Feedback
3. In Progress
4. Needs Review
5. Done

### Transitions
User actions:
- Create task → To Do
- Start task (button or drag) → In Progress
- Send feedback (Needs Feedback) → In Progress
- Approve (button or drag) (Needs Review) → Done
- Request changes (Needs Review) → In Progress

Agent actions (only while In Progress):
- Ask a question / needs input → Needs Feedback
- Provide completion summary → Needs Review
- Error → Needs Feedback (error message)

### Drag & drop (limited)
Only these drops are accepted:
- To Do → In Progress (starts the task)
- Needs Review → Done (approves the task)

All other drops are rejected.

---

## Data Model (SwiftData)

### Board
- id: UUID
- name: String
- folderBookmark: Data (security-scoped)
- tasks: [TaskItem] (relationship)

### TaskItem
- id: UUID
- title: String
- details: String
- status: TaskStatus (String raw value)
- createdAt: Date
- updatedAt: Date

Agent session + UI state:
- sessionId: String? (set when started; used for all continuations)
- sessionState: SessionState (none/active/finished/errored)
- lastAgentMessage: String? (question/summary shown prominently)
- lastAgentEventAt: Date?

Execution tracking:
- processIdentifier: Int32? (optional; useful for “running” indicator / diagnostics)

Relationships:
- logs: [LogEntry] (relationship)

### LogEntry
- id: UUID
- timestamp: Date
- role: LogRole (user/agent/system)
- text: String

Enums:
- TaskStatus: todo, needsFeedback, inProgress, needsReview, done
- SessionState: none, active, finished, errored
- LogRole: user, agent, system

Persistence:
- One ModelContainer
- Save after each state change and after processing any agent event

---

## Board Folder Access (macOS)
- On board creation: user picks a directory (NSOpenPanel).
- Store a security-scoped bookmark in `Board.folderBookmark`.
- Before launching the agent for a task:
  - resolve bookmark → URL
  - startAccessingSecurityScopedResource()
  - stopAccessing when the run finishes
- The agent writes artifacts into this folder. The folder is the source of truth for outputs.

---

## Agent Execution (Process-based)

### High-level approach
Each time a task needs agent work:
- start a `Process()` that runs an agent executable/script
- pass: board folder path, task id, session id (if present), and user input (if any)
- read structured events from stdout incrementally
- update SwiftData on the main actor as events arrive

Multiple tasks may run concurrently; each task has its own `Process` and session id.

---

## Crucial: Agent ↔ App Communication

### Requirements
- The agent must communicate status changes and results in a way the app can reliably consume without parsing free-form text.
- The app is responsible for updating SwiftData and moving the task between columns.

### Output format from the agent
The agent prints one JSON object per line to stdout (“JSONL”), e.g.:

- `{"kind":"log","message":"..."}`
- `{"kind":"needsFeedback","message":"..."}`
- `{"kind":"needsReview","message":"..."}`
- `{"kind":"failed","message":"..."}`
- `{"kind":"session","sessionId":"..."}`
- optional: `{"kind":"attachments","paths":["report.md","diff.patch"]}`

Event schema (minimal):
- kind: String
- message: String? (log text / question / summary / error)
- sessionId: String? (only for kind=session)
- paths: [String]? (relative to board folder)

### App-side event handling (single mapper)
For each received event line:
1. Decode JSON.
2. Apply to the task:
   - kind=log:
	 - append LogEntry(role: agent, text: message)
   - kind=session:
	 - task.sessionId = sessionId
	 - task.sessionState = active
   - kind=needsFeedback:
	 - task.status = needsFeedback
	 - task.lastAgentMessage = message
	 - append agent log
   - kind=needsReview:
	 - task.status = needsReview
	 - task.lastAgentMessage = message
	 - append agent log
   - kind=failed:
	 - task.status = needsFeedback
	 - task.lastAgentMessage = message
	 - task.sessionState = errored
	 - append agent log
   - kind=attachments (optional):
	 - append system log containing the paths (or show as links in UI)
3. Update timestamps and save:
   - task.updatedAt = now
   - task.lastAgentEventAt = now
   - save SwiftData

Status changes are only made via these mapped events and explicit user actions.

---

## Session Management (must survive app restart)

### Rules
- Every task runs in its own agent session.
- The session id is stored on the task (`TaskItem.sessionId`) and reused for all continuations.
- On app restart, any feedback/request-changes action uses the stored session id.

### Session lifecycle
- Start task:
  - set status=inProgress
  - launch agent without sessionId
  - agent emits kind=session with a new sessionId
  - app stores it immediately
- Continue task (feedback / request changes):
  - requires sessionId
  - app launches agent with that sessionId and the user message
- Approve:
  - status=done
  - sessionState=finished (no backend close required for the hackathon)
- If sessionId is missing or agent reports invalid session:
  - move task to needsFeedback with a system message: “Session missing/invalid. Restart task.”

Restart task option (simple):
- clear sessionId + set sessionState=none
- move to todo (or allow start directly)

---

## UI

### Structure
- Sidebar: Boards list + New Board
- Main view: horizontally scrolling columns in fixed order
- Task cards: title + status + small “running” indicator if a process is active
- Task detail sheet:
  - title, details
  - lastAgentMessage (prominent)
  - log timeline
  - actions depending on status:
	- To Do: Start
	- Needs Feedback: text input + Send feedback
	- In Progress: read-only + live log updates
	- Needs Review: Approve / Request changes (optional text input for changes)
	- Done: read-only

### Drag & drop
- Cards are draggable with task id payload.
- Only accept drops:
  - onto In Progress column if source is To Do (Start)
  - onto Done column if source is Needs Review (Approve)
- All other drops rejected.

---

## Minimum Deliverable Checklist
- Create board and select folder
- Create/edit tasks
- Start task (button + drag)
- Agent emits events that move task to Needs Feedback / Needs Review
- User feedback continues the correct session after app restart
- Approve moves to Done (button + drag)
- Logs persist and update during runs
