# Requirements: Session Timing — London & New York H4 Bars

## Status
Draft — v0.1 — detailed spec, ready-to-code pending open parameter values

## 1. Purpose

Restrict entry evaluation to the H4 bars corresponding to the London and
New York sessions. On the broker's server clock, these are the H4 bars
opening at **12:00** and **16:00**. The Asia-session bars are excluded for
now (explicitly deferred, not forgotten — see §4).

## 2. Requirements

- **REQ-11.1**: Entry evaluation (the full pipeline in file 02 §1) shall
  run only on the close of H4 bars whose **open time** matches one of the
  configured session bar times.
  ```
  input string SessionBarOpenHours = "12,16";   // broker-time hours
  ```
  Parsed at init into a list of allowed opening hours; an entry pipeline
  run is permitted only when the just-closed H4 bar's open hour is in the
  list.
- **REQ-11.2**: Clarify the evaluation moment: the bar opening at 12:00
  closes at 16:00, and the bar opening at 16:00 closes at 20:00 (broker
  time). Under this spec, signals are therefore evaluated at 16:00 and
  20:00 broker time, on the CLOSED London and NY bars respectively.
  **Confirm this is the intent** (trade the close of the session bar), vs.
  the alternative: evaluate at 12:00/16:00 on the close of the PRECEDING
  bar so the position is opened as the session bar opens. Both are
  legitimate designs; the spec defaults to close-of-session-bar. See
  Q11.1 — this materially changes behavior.
- **REQ-11.3**: Session hours shall be specified in **broker server time**
  (matching how the user stated 12:00/16:00). No timezone conversion is
  performed by the EA. Note: many brokers shift server time with US/EU
  daylight saving; if the broker's clock is DST-stable relative to the
  sessions, no action needed — otherwise the input may need seasonal
  adjustment. Flag in the EA's init log which hours are active
  (`"Session bars: 12:00, 16:00 broker time"`) so misconfiguration is
  visible.
- **REQ-11.4**: Exit evaluation is NOT session-gated. Exits (file 03) run
  on every new closed bar of their governing timeframe regardless of
  session, so positions are managed around the clock.
- **REQ-11.5**: HTF context and obstacle-map maintenance (files 01, 10) are
  NOT session-gated; caches update on their own bar closes whenever they
  occur. Only the final entry decision is session-restricted.
- **REQ-11.6**: The session filter shall be bypassable via input
  (`EnableSessionFilter`, default true) for backtesting comparisons.

## 3. Interaction Notes

- Gating order (file 02 §1 pipeline) places the session gate at stage 5 —
  AFTER scenario/freedom/obstacle checks — purely so vetoed-scenario
  logging (02 REQ-2.8) still captures what WOULD have fired outside
  session hours during forward-testing. If log volume is a concern, an
  input can move the session gate to stage 0 (cheapest, evaluates nothing
  outside sessions): `SessionGateFirst`, default false.

## 4. Deferred (explicitly out of scope for v1)

- Asia-session H4 bars (00:00/04:00/08:00 broker time): excluded now, to
  be reconsidered later per the stated plan. The `SessionBarOpenHours`
  input already supports adding them without code changes.
- Per-session behavior differences (e.g., different sizing or scenario
  sets for London vs. NY): not in v1; single unified pipeline for both
  session bars.

## 5. Open Questions

- Q11.1: **REQ-11.2 decision** — evaluate on the close of the 12:00/16:00
  bars (signals at 16:00/20:00), or on the closes immediately preceding
  them (positions open at 12:00/16:00)? This is the most consequential
  open question in this file.
- Q11.2: Confirm broker server timezone and whether 12:00/16:00 stays
  aligned with London/NY opens across DST transitions on your broker.
- Q11.3: Friday handling — should the 16:00 Friday bar (closing 20:00,
  near week close for Gold) be excluded to avoid weekend gap exposure on
  fresh positions?
