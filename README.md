# DFF Agent Tooling

Claude Code tooling for a spec-driven, human-in-the-loop **diagnose → debug →
verify** workflow, plus two small desktop helpers that make background agent
work glanceable on Windows.

Built as a prototype on top of an internal distributor-file-processing project
(the "DFF Processor"). The pipeline logic is generic; the domain references
(FAS revalidation, distributor "H5" bundles, a `Z:` share) are specific to that
project and are meant to be adapted. Paths that were machine-specific have been
replaced with a `<you>` placeholder — search for `<you>` and set your own.

## What's here

```
.claude/
  agents/
    dff-diagnose.md   # Stage 1: read-only. Diagnoses a defect against real
                      # data, writes a Diagnosis Spec. Never edits code.
    dff-debug.md      # Stage 2: implements ONLY what the approved diagnosis
                      # scoped. Edits one bundle, never core/, never commits.
    dff-verify.md     # Stage 3: read-only. Verifies the fix across multiple
                      # months (values + number formats + row counts).
  skills/
    dff-fix/SKILL.md  # Orchestrates the three agents in sequence with a
                      # mandatory human approval gate (AskUserQuestion) after
                      # each stage. Each stage's only input is the prior
                      # stage's spec file on disk.
agent-view/
  pin_agent_view.ps1  # Launches Claude Code's built-in Agent View
                      # (`claude agents`) in a Windows Terminal window pinned
                      # to the top-right corner.
tray/
  tray_server.ps1     # Persistent system-tray icon host. Color reflects the
                      # pipeline stage awaiting input: orange = diagnosis,
                      # yellow = fix, green = verified, gray = idle.
  tray_notify.ps1     # Hook endpoint: reads an AskUserQuestion payload on
                      # stdin and writes the status file the server polls.
  start_tray.ps1      # Idempotent launcher for tray_server (won't duplicate).
```

## The pipeline, in one picture

```
request spec ─▶ [dff-diagnose] ─▶ 01_diagnosis.md ─▶ ⏸ human approves
            ─▶ [dff-debug]    ─▶ 02_fix_spec.md   ─▶ ⏸ human approves
            ─▶ [dff-verify]   ─▶ 03_verification_report.md ─▶ ⏸ human decides
```

Specs live under `dff_scratch/specs/<id>/`. Nothing in the pipeline commits or
pushes to git — that stays a deliberate human action.

## Using it

1. Copy `.claude/agents/` and `.claude/skills/` into your project's `.claude/`
   directory (or a parent of it). Claude Code discovers them on session start.
2. Adjust the domain references and the `<you>` paths in the agent/skill files
   to your own project.
3. In a Claude Code session, invoke the skill (e.g. `/dff-fix <identifier>`).

### Status tray (optional, Windows)

Run `tray/start_tray.ps1` to show the status icon, then wire a Claude Code
`PreToolUse` hook on `AskUserQuestion` to call `tray/tray_notify.ps1` so the
icon updates as the pipeline reaches each gate. The color is driven by the
question's `header` text (`Diagnose` / `Debug` / `Verify`).

### Agent View launcher (optional, Windows)

Run `agent-view/pin_agent_view.ps1` to pin Claude Code's built-in
`claude agents` list to the top-right of your screen — a live view of every
running/needs-input/completed session.

## Status

Prototype. The agent/skill definitions and the Windows helpers have been
exercised, but this is a starting point to adapt, not a finished product.
