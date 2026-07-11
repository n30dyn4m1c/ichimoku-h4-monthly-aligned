# Implementation Mega-Prompts — Claude Code Web (Sonnet 5, High effort)

Four larger prompts instead of eleven small ones, sized for a single
continuous session each rather than a tight prompt-per-layer loop. Select
Sonnet 5 with high thinking effort in the Claude Code web model picker
before starting each session. Compile in MetaEditor after each mega-prompt
(not just at the very end) and paste errors back into that same session —
MQL5 still can't compile inside Claude Code, so this checkpoint stays
mandatory regardless of prompt size.

The `[FILL IN]` brackets map to open questions in
`08-open-questions-and-decisions.md`. Resolve them before pasting the
prompt in — an unresolved bracket left in place is your signal to Claude
Code to stop and ask rather than guess.

If a mega-prompt run drifts or the model loses the thread partway through,
the original granular prompts in `12-implementation-prompts.md` still work
as a fallback — drop into those for just the remaining piece rather than
re-running the whole mega-prompt.

---

## Mega-Prompt 1 — Foundation: setup, skeleton, HTF alignment

*(covers original Prompts 0–2)*

```
You are implementing an MT5 Expert Advisor in MQL5 from a written spec.
The spec lives in numbered markdown files 00–11 in this folder. Read all
of them before writing any code — start with 00-overview-and-scope.md for
orientation, then 01-timeframe-alignment.md,
05-state-management-and-gating.md, and 07-symbols-multi-instrument.md in
full detail, since this session implements those three.

STEP 1 — CLAUDE.md
Create a CLAUDE.md for this repo containing:
- One-paragraph project summary (Gold-only, MN1/W1/D1/H4 Ichimoku EA,
  H4 scenario-based entries, London/NY session gating).
- Rules: target language is MQL5 (#property strict); single .mq5 file
  named IchimokuGoldH4.mq5 unless a module grows too large, in which case
  .mqh includes are allowed; every function must map to a REQ-x.x number
  from the specs in a comment; all tunable values must be `input`
  parameters per the specs, never hardcoded; I compile in MetaEditor and
  paste errors back to you — do not assume a build succeeded.
- A decision log section listing every open question from
  08-open-questions-and-decisions.md still unresolved, marked BLOCKED.
  Whenever you reach a point in later work that depends on a BLOCKED
  item, stop and ask me rather than choosing a default silently.

STEP 2 — Skeleton
Create IchimokuGoldH4.mq5 with:
- All input parameters needed so far: Ichimoku periods, symbol list
  defaulting to "XAUUSD,GOLD,GOLDm#", session hours "12,16", and every
  distance/threshold input named anywhere in
  10-obstacles-targets-freedom.md, using that spec's default values (you
  won't wire the logic using them yet, but declare them now so later
  sessions don't need to touch this section again).
- Symbol parsing/validation per REQ-7.4, MAX_SYMS small per REQ-7.5.
- Ichimoku handle matrix ich[sym][4] for MN1/W1/D1/H4 per REQ-1.2, with
  proper release in OnDeinit.
- Per-symbol state (flat/long/short), per-symbol new-H4-bar gating per
  REQ-5.1/5.2, and an independent new-D1-bar gate per REQ-5.3.
- SyncStateFromPositions per REQ-5.6 with a distinct MAGIC number.
- OnTick calling stub functions for the six pipeline stages from
  02-entry-conditions.md section 1, each currently returning
  "not implemented" and logging.

STEP 3 — HTF alignment module
Implement, replacing the relevant stub:
- CheckAlign(sym, tfIdx) exactly per REQ-1.3, including the chikou-position
  offsets (chikou buffer at sh+Kijun, cloud at chikou's position at
  sh+2*Kijun) and the insufficient-history fallback per REQ-1.8.
- HTF context check per REQ-1.5: MN1, W1, D1 must share a non-zero
  direction; return that direction.
- Caching per Q1.1, resolved as: recompute MN1/W1/D1 alignment only when
  their own bar closes; store per-symbol cached values with the bar time
  that produced them.
Wire this into pipeline stage 1. Add verbose logging of the four
directions whenever the H4 gate fires.

When done, summarize what's implemented vs. still stubbed, and list
anything you deliberately deferred.
```

---

## Mega-Prompt 2 — Obstacle/target subsystem

*(covers original Prompts 3–4; this is the densest single subsystem —
keep it its own session even in the consolidated version)*

```
Read 10-obstacles-targets-freedom.md in full before writing anything —
this session implements all of it.

STEP 1 — Detection primitives (no trading side effects)
- Flat-line detection per REQ-10.1 (kijun and SSB, FlatTolerance,
  FlatMinBars per line type, FlatScanDepth) on H4, D1, W1, MN1.
- The per-symbol magnet map structure per REQ-10.3, rebuilt on each
  timeframe's own bar close (reuse the caching pattern from the HTF
  alignment module already in the codebase).
- Fractal swing high/low detection per REQ-10.14, significance filter per
  REQ-10.15 (prominence in ATR), scan depths per REQ-10.16, and consumed-
  swing removal per REQ-10.17.
- ATR(14) on H4 as the shared distance unit, computed once per bar and
  reused rather than recalculated per check.
- A debug function that dumps the current magnet map and swing map for a
  symbol to the Experts log, so I can eyeball detection quality on a
  chart before anything downstream uses it. Call this out clearly in your
  summary — I will test it manually before you continue to Step 2 if I
  choose to pause here.

STEP 2 — Freedom & veto logic
- ChikouFree per REQ-10.5 (clearance in ATR, scan window both directions
  from chikou's position).
- Tenkan stretch guard per REQ-10.2.
- The obstacle map per REQ-10.9 combining: flat lines (from Step 1), D1/
  W1/MN1 cloud boundaries, significant swings (H4/D1), and near non-flat
  HTF kijun.
- PriceFree per REQ-10.7/10.8 against the nearest obstacle in trade
  direction.
- Veto weighting per REQ-10.10: MN1/W1 hard veto, D1 veto by default
  behind AllowNearD1Obstacle, H4 swing becomes target or veto by distance.
  [FILL IN if you have a preference on Q10.4 — hard veto vs. size
  reduction for near-D1-obstacle cases; otherwise implement the spec's
  default (hard veto behind the input flag) as written.]
- Target selection per REQ-10.12/10.13 (internal target by default,
  UseHardTP input).
- Full audit logging per REQ-10.11: every evaluation logs which obstacle
  vetoed or was chosen, its timeframe, and distance in ATR.

Wire Step 2 into pipeline stages 3 and 4. Do not touch scenario detection
(stage 2) or order placement (stage 6) in this session.

When done, summarize what's implemented, flag any of the file-10 default
parameter values (Q10.1) that you think are worth reconsidering once you
see them in context, and note Q10.2 (round-number levels) as still
deferred per the spec unless I've told you otherwise above.
```

---

## Mega-Prompt 3 — Scenario engine, session gate, exit engine

*(covers original Prompts 5–7; this is the core trading-logic session —
resolve your exit-rule decisions before pasting this in)*

```
Read 02-entry-conditions.md, 11-session-timing.md, and
03-exit-conditions.md in full before writing anything — this session
implements all three.

STEP 1 — Scenario engine (file 02)
- Rejection-candle detector per REQ-2.1/2.2 (pin bar and engulfing, all
  parameters as inputs), direction-symmetric.
- Scenario detectors S1–S5 exactly as specified in section 4, each its
  own function returning bool, written for longs and mirrored for shorts.
  S1 must be transition-based (previous closed H4 bar failed the
  condition set) — track previous-bar S1 state per symbol and initialize
  it conservatively on restart per REQ-5.7.
- S6 as an overlay per its spec: only valid alongside another scenario;
  tags the signal and selects the magnet as target (Q2.4 resolved as:
  target selection only, no size change).
- Priority-ordered dispatcher per REQ-2.3 (S1→S5→S2→S4→S3), per-scenario
  enable inputs per REQ-2.4, one-entry-per-trigger state per REQ-2.5.
- Stage/reason logging per REQ-2.6 and verbose vetoed-scenario logging
  per REQ-2.8.
Wire into pipeline stage 2.

STEP 2 — Session gate (file 11)
- SessionBarOpenHours parsing and the entry gate per REQ-11.1.
- Evaluation moment per REQ-11.2, resolved as: [FILL IN — "close of the
  12:00/16:00 bars, signal fires at 16:00/20:00" OR "close of the
  preceding bars so positions open at 12:00/16:00"]. Implement exactly
  that and add a one-line comment explaining the choice so it's not
  ambiguous on re-read.
- Exits and cache maintenance never session-gated per REQ-11.4/11.5.
- EnableSessionFilter bypass per REQ-11.6, gate placement per section 3
  (SessionGateFirst input, default false).
- Init log line stating active session hours per REQ-11.3.
- [FILL IN if resolved: Q11.3, Friday 16:00 bar exclusion; otherwise
  leave unimplemented and flag it in your summary.]
Wire into pipeline stage 5.

STEP 3 — Exit engine (file 03)
My decisions on its open questions:
- Q3.1 (which exit candidates): [FILL IN — e.g., "Candidate 1 Daily
  kijun cross as primary, Candidate 6 ATR stop as backstop"]
- Q3.2 (hard stop): [FILL IN]
- Q3.3 (exit paired to entry scenario?): [FILL IN]
Implement exactly those, honoring REQ-3.1–3.6: gated on the governing
timeframe's bar close, closes all positions for the symbol under our
magic, resets state, exposes all parameters as inputs, logs which rule
fired. If any bracketed answer above is still blank, stop and ask me
instead of choosing.

Do NOT touch sizing or order placement (stage 6) this session — leave it
stubbed. When done, summarize what's implemented and re-list any
brackets above I left blank.
```

---

## Mega-Prompt 4 — Sizing, equity alert, review & traceability

*(covers original Prompts 8–10; final session before live/demo testing)*

```
STEP 1 — Sizing & order placement (file 04)
Read 04-risk-position-sizing.md. My decisions:
- Q4.1 (tiers/formula): [FILL IN — or "single order, fixed 0.10 lots for
  forward-testing; tier table later"]
- Q4.2 / Q4.3: [FILL IN]
Implement sizing per those answers plus REQ-4.2 (magic set before
orders), REQ-4.3 (SL/TP consistent with the exit engine and UseHardTP
already in the codebase), REQ-4.4 (batch counts as open if ≥1 fill).
Wire pipeline stage 6, removing the last stub. Entry alerts must state
symbol, direction, scenario ID, target, and distance-to-target in ATR.

STEP 2 — Equity alert (file 06)
Read 06-equity-alert-notifications.md. Implement REQ-6.1–6.6. Resolve
Q6.1 as H4-gated (the once-per-day guard makes it equivalent) and Q6.2 as
[FILL IN: floating equity vs. realized]. Account-scoped global variables,
once-per-day guard, Alert plus optional push.

STEP 3 — Full review pass
Review IchimokuGoldH4.mq5 against every REQ number in files 01, 02, 03,
04, 05, 06, 07, 10, 11 and every decision resolved across this prompt
series:
1. Produce a traceability table: REQ → function → status (implemented /
   partial / missing / intentionally deferred).
2. Check MQL5-specific pitfalls: series indexing direction on every
   CopyRates/CopyBuffer, handle validity, division by zero on ATR,
   behavior when history is missing on MN1 (REQ-1.8), and restart paths
   (REQ-5.6/5.7).
3. List which inputs I should sweep first in the Strategy Tester and
   sensible ranges, prioritizing the file-10 distance parameters flagged
   in Q10.1.
Fix anything the review finds, then output the final file and the
traceability table together.
```

---

## Usage notes

- Compile after every mega-prompt, not just at the end — a failed build
  three sessions deep is much harder to unwind than one caught
  immediately.
- Each mega-prompt assumes the previous one's code is already in the
  repo; run them strictly in order.
- Every `[FILL IN]` bracket needs a real answer pasted in before you send
  the prompt — leaving one blank on purpose is fine (it tells Claude Code
  to stop and ask), but leaving one blank by accident is how a guessed
  default quietly ends up in the strategy.
- Keep the spec files (00–11) in the repo permanently. The traceability
  table in Mega-Prompt 4 is only meaningful if REQ numbers stay stable —
  if you revise a spec file mid-build, tell Claude Code which REQ numbers
  changed rather than asking it to re-diff everything.
