# EA Requirements: MN1-W1-D1-H4 Ichimoku Alignment & Breakout

## Status
Draft — v0.2 — for review

## 1. Purpose

Define requirements for an MT5 Expert Advisor that trades Ichimoku alignment
across Monthly, Weekly, Daily, and H4 timeframes, entering on a confirmed
price and chikou breakout on H4 in the direction of the higher-timeframe
trend.

## 2. Timeframe Scope

```
TF_COUNT = 4
tfs[] = { PERIOD_MN1, PERIOD_W1, PERIOD_D1, PERIOD_H4 }
```

- MN1, W1, D1 establish trend context (alignment).
- H4 is the fastest timeframe in use and drives both the entry trigger and
  the bar-by-bar evaluation cycle.
- No timeframe faster than H4 is in scope for this EA.

## 3. Core Concepts

- **Alignment**: on a given timeframe, price (close) and the chikou span are
  both positioned consistently above or below tenkan, kijun, and the cloud —
  the standard Ichimoku "everything stacked one way" read.
- **Breakout**: a specific, well-defined event on H4 (still to be finalized —
  see `02-entry-conditions.md`) that confirms the moment to enter, as
  opposed to entering simply because alignment happens to be present.
- **Exit**: a defined condition for closing an open position (still to be
  finalized — see `03-exit-conditions.md`).

## 4. Out of Scope (unless added later)

- Any timeframe below H4
- Trailing stop / partial close management (unless added via exit conditions
  exploration)
- Backtesting/optimization harness

## 5. Open Decisions Tracker

| # | Decision | File | Status |
|---|---|---|---|
| 1 | Entry scenario parameters & priorities | `02-entry-conditions.md` | Open — detailed spec drafted |
| 2 | Exit condition(s) — under active exploration | `03-exit-conditions.md` | Open — expanding |
| 3 | Equity alert gating interval | `06-equity-alert-notifications.md` | Open |
| 4 | Position sizing table | `04-risk-position-sizing.md` | Open |
| 5 | Symbol variant handling (Gold only) | `07-symbols-multi-instrument.md` | Open |
| 6 | Regulatory check before accepting family capital | `09-investment-plan-and-fee-structure.md` | Open — blocks all fee decisions |
| 7 | Account structure (individual vs. pooled) | `09-investment-plan-and-fee-structure.md` | Open |
| 8 | Fee/commission structure and rate | `09-investment-plan-and-fee-structure.md` | Open |
| 9 | Obstacle/target distance parameter defaults | `10-obstacles-targets-freedom.md` | Open |
| 10 | Session bar evaluation moment (close of session bar vs. open) | `11-session-timing.md` | Open — most consequential |

## 6. File Index

1. `00-overview-and-scope.md` — this file
2. `01-timeframe-alignment.md` — MN1/W1/D1/H4 alignment requirements
3. `02-entry-conditions.md` — H4 Ichimoku scenario catalog (S1–S6) & entry pipeline
4. `03-exit-conditions.md` — exit condition exploration (multiple candidates)
5. `04-risk-position-sizing.md` — lot sizing / equity tiers
6. `05-state-management-and-gating.md` — bar gating, state tracking, restart recovery
7. `06-equity-alert-notifications.md` — weekly profit-withdrawal alert
8. `07-symbols-multi-instrument.md` — Gold symbol variants (`XAUUSD`, `GOLD`, `GOLDm#`) and handling
9. `08-open-questions-and-decisions.md` — consolidated Q&A log
10. `09-investment-plan-and-fee-structure.md` — family capital, account structure, fee options
11. `10-obstacles-targets-freedom.md` — flat lines/magnets, swings, multi-TF obstacles, freedom to move
12. `11-session-timing.md` — London/NY H4 session gating
13. `12-implementation-prompts.md` — granular per-layer Claude Code prompts (11 prompts)
14. `13-implementation-mega-prompts.md` — consolidated 4-prompt version for Claude Code web / Sonnet 5 High
