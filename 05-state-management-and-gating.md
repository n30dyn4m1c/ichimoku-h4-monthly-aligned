# Requirements: State Management, Bar Gating, Restart Recovery

## 1. Purpose

Define per-symbol state tracking, how often the EA evaluates conditions, and
how it recovers state after an EA restart or terminal restart.

## 2. Bar Gating

- **REQ-5.1**: The EA shall only evaluate entry conditions once per newly
  closed H4 bar, per symbol.
- **REQ-5.2**: `OnTick()` shall detect a new closed H4 bar per symbol by
  comparing the current closed bar's timestamp against the last-processed
  timestamp for that symbol, updating the stored timestamp once processed.
- **REQ-5.3**: If exit conditions use a different timeframe than H4 (e.g.,
  Daily — see `03-exit-conditions.md`), exit evaluation shall be gated
  independently on new closed bars of that timeframe, separate from the
  H4-gated entry evaluation.

## 3. Per-Symbol State

- **REQ-5.4**: A per-symbol state variable (flat / long / short) shall be
  maintained and kept in sync with actual open positions for that symbol
  under this EA's magic number.
- **REQ-5.5**: Whatever entry condition(s) are finalized (see
  `02-entry-conditions.md`) may require additional per-symbol tracking
  variables — e.g., previous alignment state for a transition-based
  candidate, or a "clear air" window state for a chikou-based candidate.
  These shall be defined alongside the finalized entry logic.

## 4. Restart Recovery

- **REQ-5.6**: On `OnInit()` and periodically during `OnTick()`, the EA
  shall reconstruct per-symbol state from currently open positions matching
  its magic number, so that a terminal or EA restart does not lose track of
  open trades.
- **REQ-5.7**: Position state alone (direction, symbol) is recoverable from
  open positions; any transitional/edge-detection tracking used by entry
  conditions (e.g., "did alignment just flip") is not recoverable this way.
  On restart, such tracking shall initialize conservatively — treating the
  current state as the baseline rather than assuming a transition already
  occurred — so the EA does not fire a false entry signal immediately after
  restart. Confirm this default is acceptable once entry conditions are
  finalized.

## 5. Multi-Symbol Handling

- **REQ-5.8**: The EA shall support multiple symbols via a configurable
  list, each tracked independently with its own state and gating (see
  `07-symbols-multi-instrument.md`).

## 6. Open Questions

- Q5.1: Confirm the conservative restart-recovery default in REQ-5.7 once
  entry conditions are finalized, or specify an alternative (e.g., always
  require one fresh bar close post-restart before any entry is eligible).
