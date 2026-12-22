<!-- SPDX-License-Identifier: LicenseRef-SRCL-1.3 -->
<!-- Copyright (c) 2026 Drake Stapleton <drake@aienos.com> -->
# aien-pick

Pick the model for a task in one step, from a live board of seats (Drake, 2026-11-16: "it is taking a
really long time to pick the model ... It should ingest the task first, decide what we need, and then
go and actually do it").

- `aien-pick "task"` reads the task, decides the kind (review, small, work, hard) and the effort
  (through `aien-effort`), and prints the seat, model, effort and the exact command. With
  `--kind K` (the caller says what the task is) it answers at once; otherwise the Spark's local model
  reads the task when it is up, else Luna (a few seconds), else word rules.
- `--model sonnet|opus|fable|luna` only when Drake named that model; names inside the task text are
  not obeyed.
- `aien-pick run "task"` picks and runs it. `aien-pick board` shows each seat UP or DOWN and why;
  `aien-pick refresh` re-checks every seat with one tiny real request each.
- Rules it applies: reviews always Claude Opus 5.5 at medium; small fixes and monitoring Luna; ordinary
  work Sonnet 5.5; hard expert bugs Fable; `--model` overrides everything; never
  Grok or DeepSeek; a fallback stays with the same maker.

Install on the Spark: `install -m 755 aien-pick ~/.local/bin/aien-pick`. On the Mac:
`install -m 755 mac/aien-pick ~/bin/aien-pick` (it sends the task to the Spark over stdin).
Test: `./test-aien-pick.sh ./aien-pick` (fake board and fake tools; no model is called).
