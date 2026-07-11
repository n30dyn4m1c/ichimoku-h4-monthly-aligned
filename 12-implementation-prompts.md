# Implementation Prompts — Claude Code (Opus 4.8)

Run these in order in Claude Code, from the folder containing the spec
files (00–11) and where the `.mq5` will live. Select the Opus model with
`/model` (model string: `claude-opus-4-8`).

Each prompt is one working session / one commit. Compile in MetaEditor
after each phase and paste any compiler errors back into the same session
before moving on — MQL5 can't be compiled from Claude Code's shell, so you
are the compile loop.

---

## Prompt 0 — Project setup & CLAUDE.md

```
You are implementing an MT5 Expert Advisor in MQL5 from a written spec.
The spec lives in numbered markdown files 00–11 in this folder. Read
00-overview-and-scope.md fully now, and skim the file index so you know
where every subsystem is specified.

Create a CLAUDE.md for this repo containing:
- One-paragraph project summary (Gold-only, MN1/W1/D1/H4 Ichimoku EA,
  H4 scenario-based entries, London/NY session gating).
- Rules: target language is MQL5 (#property strict); single .mq5 file
  named IchimokuGoldH4.mq5 unless a module grows too large, in which case
  .mqh includes are allowed; every function must map to a REQ-x.x number
  from the specs in a comment; all tunable values must be `input`
  parameters per the specs, never hardcoded; I compile in MetaEditor and
  paste errors back to you.
- Decision log section listing the open questions from
  08-open-questions-and-decisions.md that are still unresolved, marked
  BLOCKED, so you never silently invent an answer — ask me instead.

Do not write any EA code yet. Output CLAUDE.md and a short build-order
plan matching the phases you find in 02-entry-conditions.md section 1.
```

---

## Prompt 1 — Skeleton: inputs, handles, gating, state

```
Read 01-timeframe-alignment.md, 05-state-management-and-gating.md, and
07-symbols-multi-instrument.md.

Create IchimokuGoldH4.mq5 with only the skeleton — no trading logic:
- All input parameters defined so far across the specs (Ichimoku periods,
  symbol list defaulting to "XAUUSD,GOLD,GOLDm#", session hours "12,16",
  and every distance/threshold input named in 10-obstacles-targets-freedom.md
  with the spec's default values).
- Symbol parsing/validation per REQ-7.4, MAX_SYMS small per REQ-7.5.
- Ichimoku handle matrix ich[sym][4] for MN1/W1/D1/H4 per REQ-1.2, with
  proper release in OnDeinit.
- Per-symbol state (flat/long/short), per-symbol new-H4-bar gating per
  REQ-5.1/5.2, and an independent new-D1-bar gate per REQ-5.3.
- SyncStateFromPositions per REQ-5.6 with a distinct MAGIC number.
- OnTick calling stub functions for the six pipeline stages from
  02-entry-conditions.md section 1, each currently returning
  "not implemented" and logging.
Compile-readiness matters more than completeness. List anything from the
specs you deliberately deferred.
```

---

## Prompt 2 — HTF alignment module (file 01)

```
Read 01-timeframe-alignment.md again. Implement:
- CheckAlign(sym, tfIdx) exactly per REQ-1.3, including the chikou-position
  offsets (chikou buffer at sh+Kijun, cloud at chikou's position at
  sh+2*Kijun) and the insufficient-history fallback per REQ-1.8.
- HTF context check per REQ-1.5: MN1, W1, D1 must share a non-zero
  direction; return that direction.
- Caching per Q1.1: recompute MN1/W1/D1 alignment only when their own bar
  closes; store per-symbol cached values with the bar time that produced
  them. (I am resolving Q1.1 as: cache until new bar.)
Wire this into pipeline stage 1. Add verbose logging of the four
directions whenever the H4 gate fires.
```

---

## Prompt 3 — Obstacle/target subsystem part 1: flat lines & swings (file 10)

```
Read 10-obstacles-targets-freedom.md sections 2 and 7. Implement, as pure
detection functions with no trading side effects:
- Flat-line detection per REQ-10.1 (kijun and SSB, FlatTolerance,
  FlatMinBars per line type, FlatScanDepth) on H4, D1, W1, MN1.
- The per-symbol magnet map structure per REQ-10.3, rebuilt on each
  timeframe's own bar close (reuse the caching pattern from Prompt 2).
- Fractal swing high/low detection per REQ-10.14, significance filter per
  REQ-10.15 (prominence in ATR), scan depths per REQ-10.16, and consumed-
  swing removal per REQ-10.17.
- ATR(14) on H4 as the shared distance unit.
Add a debug function that dumps the current magnet map and swing map for
a symbol to the Experts log, so I can eyeball detection quality on a
chart before any trading logic uses it.
```

---

## Prompt 4 — Obstacle/target subsystem part 2: freedom & veto logic (file 10)

```
Read 10-obstacles-targets-freedom.md sections 3–6 and 8. Implement:
- ChikouFree per REQ-10.5 (clearance in ATR, scan window both directions
  from chikou's position).
- Tenkan stretch guard per REQ-10.2.
- The obstacle map per REQ-10.9 combining: flat lines (from Prompt 3),
  D1/W1/MN1 cloud boundaries, significant swings (H4/D1), and near
  non-flat HTF kijun.
- PriceFree per REQ-10.7/10.8 against the nearest obstacle in trade
  direction.
- Veto weighting per REQ-10.10: MN1/W1 hard veto, D1 veto by default
  behind AllowNearD1Obstacle, H4 swing becomes target or veto by distance.
- Target selection per REQ-10.12/10.13 (internal target by default,
  UseHardTP input).
- Full audit logging per REQ-10.11: every evaluation logs which obstacle
  vetoed or was chosen, its timeframe, and distance in ATR.
Wire into pipeline stages 3 and 4.
```

---

## Prompt 5 — Scenario engine S1–S6 (file 02)

```
Read 02-entry-conditions.md fully. Implement:
- Rejection-candle detector per REQ-2.1/2.2 (pin bar and engulfing, all
  parameters as inputs), direction-symmetric.
- Scenario detectors S1–S5 exactly as specified in section 4, each as its
  own function returning bool, written for longs and mirrored for shorts.
  S1 must be transition-based (previous closed H4 bar failed the
  condition set). Track the previous-bar S1 state per symbol and
  initialize it conservatively on restart per REQ-5.7.
- S6 as an overlay per its spec: only valid alongside another scenario;
  for now it tags the signal and selects the magnet as target (Q2.4
  resolved as: target selection only, no size change).
- Priority-ordered dispatcher per REQ-2.3 (S1→S5→S2→S4→S3), per-scenario
  enable inputs per REQ-2.4, and one-entry-per-trigger state per REQ-2.5.
- Stage/reason logging per REQ-2.6 and verbose vetoed-scenario logging
  per REQ-2.8.
Wire into pipeline stage 2. Do NOT place orders yet — stage 6 stays
stubbed.
```

---

## Prompt 6 — Session gate (file 11)

```
Read 11-session-timing.md. Implement:
- SessionBarOpenHours parsing and the entry gate per REQ-11.1.
- Evaluation moment per REQ-11.2: [FILL IN YOUR Q11.1 DECISION HERE —
  either "close of the 12:00/16:00 bars" or "close of the preceding bars
  so entries occur at 12:00/16:00 open"]. Implement exactly that and
  add a one-line comment explaining the choice.
- Exits and cache maintenance never session-gated per REQ-11.4/11.5.
- EnableSessionFilter bypass per REQ-11.6 and gate placement per
  section 3 (SessionGateFirst input, default false).
- Init log line stating active session hours per REQ-11.3.
```

---

## Prompt 7 — Exit engine (file 03)

```
Read 03-exit-conditions.md. My decisions on its open questions:
- Q3.1 (which exit candidates): [FILL IN — e.g., "Candidate 1 Daily kijun
  cross as primary, Candidate 6 ATR stop as backstop"]
- Q3.2 (hard stop): [FILL IN]
- Q3.3 (exit paired to entry scenario?): [FILL IN]
Implement exactly those, honoring REQ-3.1–3.6: gated on the governing
timeframe's bar close, closes all positions for the symbol under our
magic, resets state, exposes all parameters as inputs, logs which rule
fired. If any of my bracketed answers above are still blank, stop and
ask me instead of choosing.
```

---

## Prompt 8 — Sizing & order placement (file 04)

```
Read 04-risk-position-sizing.md. My decisions:
- Q4.1 (tiers/formula): [FILL IN — or "single order, fixed 0.10 lots for
  forward-testing; tier table later"]
- Q4.2 / Q4.3: [FILL IN]
Implement sizing per those answers plus REQ-4.2 (magic set before
orders), REQ-4.3 (SL/TP consistent with the exit engine from Prompt 7 and
UseHardTP from Prompt 4), REQ-4.4 (batch counts as open if ≥1 fill).
Wire pipeline stage 6 and remove the last stub. Entry alerts must state
symbol, direction, scenario ID, target, and distance-to-target in ATR.
```

---

## Prompt 9 — Equity alert (file 06)

```
Read 06-equity-alert-notifications.md. Implement REQ-6.1–6.6. Resolve
Q6.1 as H4-gated (the once-per-day guard makes it equivalent) and Q6.2 as
[FILL IN: floating equity vs realized]. Account-scoped global variables,
once-per-day guard, Alert plus optional push.
```

---

## Prompt 10 — Review pass & tester prep

```
Do a full review pass of IchimokuGoldH4.mq5 against every REQ number in
files 01, 02, 05, 06, 07, 10, 11 and my resolved decisions:
1. Produce a traceability table: REQ → function → status
   (implemented / partial / missing / intentionally deferred).
2. Check MQL5-specific pitfalls: series indexing direction on every
   CopyRates/CopyBuffer, handle validity, division by zero on ATR,
   behavior when history is missing on MN1 (REQ-1.8), and restart paths
   (REQ-5.6/5.7).
3. List which inputs I should sweep first in the Strategy Tester and
   sensible ranges, prioritizing the file-10 distance parameters flagged
   in Q10.1.
Fix anything the review finds, then output the final file.
```

---

## Usage notes

- Prompts 6–9 contain **[FILL IN]** brackets that map 1:1 to open
  questions in `08-open-questions-and-decisions.md`. Resolve those before
  running the prompt, or let Claude Code stop and ask — both work, but
  don't let it guess.
- If a session's context gets long, start a fresh session; CLAUDE.md plus
  the spec files carry the state, so nothing is lost.
- Keep the specs in the repo permanently — Prompt 10's traceability table
  is only meaningful if the REQ numbers stay stable. If you change a spec
  file mid-build, tell Claude Code which REQ numbers changed rather than
  asking it to re-diff everything.
