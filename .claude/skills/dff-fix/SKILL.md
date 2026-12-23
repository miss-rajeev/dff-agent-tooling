---
name: dff-fix
description: Spec-driven diagnose→debug→verify pipeline for a DFF Processor distributor defect (H5/stable_key/tracker row), with a mandatory human approval gate after every stage. Use when asked to "run /dff-fix", "spec-driven fix", or "diagnose/debug/verify H5 <n>" as a pipeline rather than ad hoc.
---

# /dff-fix — spec-driven diagnose → debug → verify

Three scoped subagents (`dff-diagnose`, `dff-debug`, `dff-verify`, defined in
`.claude/agents/`) run in sequence. Each one's *only* input is the previous
stage's written spec file under `dff_scratch/specs/<H5>/` — not chat history,
not assumption. **A human must approve each spec before the next stage runs.**
Never skip a gate, never let a stage proceed on an unapproved spec.

## ⚠️ Standing rule for this skill: no git writes, ever, unless explicitly told

This pipeline is for prototyping. **Never run `git add`, `git commit`, `git
push`, `git checkout --`, `git reset`, or `git clean` as part of this
skill** — not at the final gate, not automatically, not to "clean up" after
an abort. None of the three subagents are allowed to touch git state either
(enforced in their own instructions) — if one tries, that's a bug in this
skill, not expected behavior. The verify stage's final output is a report,
full stop. If the user separately and explicitly asks you to commit
something, that's a distinct request outside this skill's scope — confirm
with them which files, on which branch, before doing it.

## Stage 0 — set up the request spec

1. Resolve identity: H5 number, `stable_key`, and bundle path. If the user
   gave a bare H5 or pasted a tracker row, look it up yourself first (newest
   `Distributor Finance Automation Status(Master File) (N).csv` in
   `Downloads`, `cp1252`, header row index 2) rather than making the
   diagnose agent re-derive it — it should spend its budget on the real
   diagnosis, not on re-finding what you already have.
2. `mkdir -p dff_scratch/specs/<H5>`.
3. Write `dff_scratch/specs/<H5>/00_request.md`: H5, stable_key, bundle path,
   distributor/division, the tracker row (pasted verbatim if the user gave
   one), and any constraint the user stated up front (e.g. "only look at
   Oct/Nov", "I think it's a format issue"). This file is the spec contract
   for stage 1 — don't skip writing it even if the ask seems simple.

## Stage 1 — Diagnose

1. `Agent({description: "Diagnose H5 <h5>", subagent_type: "dff-diagnose", prompt: "Read dff_scratch/specs/<H5>/00_request.md and write your diagnosis to dff_scratch/specs/<H5>/01_diagnosis.md per your instructions."})`.
2. When it completes, `Read` `01_diagnosis.md` yourself and present a
   **concise** summary to the user: root cause (one sentence), category,
   proposed fix layer, and any flagged risk/platform concern. Don't just dump
   the raw file — but make clear the full file is there to read.
3. `AskUserQuestion`: use `header: "Diagnose"` exactly — a desktop tray icon
   (see "Status tray icon" below) watches for this header and turns orange.
   Options: **Approve** (proceed to debug) / **Request changes** (ask what to
   revise, then re-invoke the same agent via `SendMessage` with the feedback,
   pointing it at the existing `01_diagnosis.md` to revise in place) /
   **Abort** (stop; leave the spec files as a record of what was found).
4. If the diagnosis flags a **platform-layer (`core/`) root cause**, say so
   explicitly before asking — that needs the owner's sign-off on blast radius,
   not just a routine approve.

## Stage 2 — Debug

Only after Stage 1 is approved.

1. `Agent({description: "Fix H5 <h5> per approved diagnosis", subagent_type: "dff-debug", prompt: "Read the APPROVED dff_scratch/specs/<H5>/01_diagnosis.md and implement the fix, writing dff_scratch/specs/<H5>/02_fix_spec.md per your instructions."})`.
2. When it completes, `Read` `02_fix_spec.md` **and** run `git diff --stat`
   yourself to confirm only the expected bundle files changed — nothing in
   `core/`, `run_pipeline.py`, `run_all.py`, or outside the named bundle.
3. Present the summary + the actual diff to the user.
4. `AskUserQuestion`: use `header: "Debug"` exactly — turns the tray icon
   yellow. Options: **Approve** (proceed to verify) / **Request changes**
   (feedback → re-invoke `dff-debug` via `SendMessage`) / **Abort** (stop;
   leave the uncommitted change in the working tree for the user to inspect
   or discard themselves — do not `git checkout --` it for them without being
   asked).

## Stage 3 — Verify

Only after Stage 2 is approved.

1. `Agent({description: "Verify H5 <h5> fix", subagent_type: "dff-verify", prompt: "Read dff_scratch/specs/<H5>/01_diagnosis.md and the APPROVED dff_scratch/specs/<H5>/02_fix_spec.md, run verification, and write dff_scratch/specs/<H5>/03_verification_report.md per your instructions."})`.
2. When it completes, `Read` `03_verification_report.md` and present the
   per-month PASS/FAIL table and recommendation to the user.
3. `AskUserQuestion`: use `header: "Verify"` exactly — turns the tray icon
   green. Options: **Looks good — I'll handle commit/push myself** (stop
   here; this skill does not commit) / **Send back to debug** (feedback →
   `SendMessage` to the `dff-debug` agent, then re-run Stage 3) / **Escalate /
   not a code fix** (stop; summarize why for the tracker).

## Status tray icon

A system-tray icon (`project_distributor_f\agent\tray\tray_server.ps1`)
reflects the pipeline's state so you don't have to keep this window open to
know when input is needed: **orange** = diagnosis awaiting approval,
**yellow** = fix awaiting approval, **green** = verification done, **gray**
= idle, **blue** = some other question is pending. It's driven entirely by
a `PreToolUse` hook on `AskUserQuestion` in `.claude/settings.json`, which
reads the question's `header` field and writes a status file the tray
process polls — that's why each gate above must use the exact header text
given. A `SessionStart` hook launches the tray if it isn't already running;
right-click it and choose Exit to stop it. Nothing about the tray touches
git or the pipeline itself — it's a side-channel notification only.

## Notes

- Keep every subagent's prompt pointed at file paths, not pasted context —
  that's the point of writing specs: each stage's scope is exactly what's on
  disk, reviewable and diffable, not whatever happened to be said in chat.
- If the user re-runs `/dff-fix` for an H5 that already has a
  `dff_scratch/specs/<H5>/` folder from a prior session, ask whether to
  resume from the last approved stage or start over — don't silently
  overwrite `01_diagnosis.md`/`02_fix_spec.md` from a previous round.
- `dff_scratch/` is scratch, not tracked by git convention in this repo —
  fine to write freely there, but never `git add` the directory wholesale if
  the user later does commit something.
