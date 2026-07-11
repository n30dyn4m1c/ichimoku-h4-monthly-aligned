# Requirements: Exit Conditions

## 1. Purpose

Define what closes an open position. Like entry conditions, this file is
structured as an open exploration space — multiple candidates listed below,
not yet narrowed to one.

## 2. Baseline Precondition (applies to all candidates below)

- **REQ-3.1**: Exit conditions apply only while a position is open for a
  given symbol (`state[s] != 0`).
- **REQ-3.2**: On a triggered exit, all open positions for that symbol
  under this EA's magic number shall be closed, and per-symbol state reset
  to flat.

## 3. Candidate Exit Conditions

### Candidate 1 — Daily Kijun Cross
Exit when the most recently closed Daily bar closes on the wrong side of
the Daily kijun line relative to position direction.

### Candidate 2 — H4 Kijun Cross
Exit when the most recently closed H4 bar closes on the wrong side of the
H4 kijun line. Tighter/faster than Candidate 1, more reactive to H4 noise.

### Candidate 3 — Realignment Loss
Exit when any of MN1, W1, D1, H4 flips out of alignment with the position
direction (the entry's trend-context thesis no longer holds). Most
conservative trigger tied directly to the original entry rationale, likely
slower to react.

### Candidate 4 — Cloud Re-Entry (H4 or Daily)
Exit when price closes back inside the cloud on H4 or Daily, having
previously broken out of it (pairs naturally with an entry rule that uses a
kumo/cloud breakout, e.g. Candidate 4 in `02-entry-conditions.md`).

### Candidate 5 — Chikou Re-Obstruction
Exit when the chikou span becomes obstructed again (crosses back into
recent price action) after previously being "clear" — the mirror image of
the chikou breakout entry idea (Candidate 3 in `02-entry-conditions.md`).

### Candidate 6 — Fixed Structural Stop
A hard stop-loss (fixed pips, ATR-based, or swing-based) independent of any
Ichimoku signal, layered on top of whichever signal-based exit is chosen,
as a risk backstop.

### Candidate 7 — Time-Based Exit
Exit after a maximum hold period (e.g., N H4 bars or N Daily bars) if no
other exit condition has triggered, to cap exposure duration.

### (space for more candidates as this is expanded)

## 4. Combination Logic (to be defined)

- Single exit rule, or layered (e.g., Candidate 1 as primary signal exit,
  Candidate 6 as a hard backstop running concurrently)?
- Should different exit rules apply depending on which entry candidate
  triggered the trade?

## 5. Requirements Once Finalized

- **REQ-3.3**: Exit evaluation shall occur once per newly closed bar on
  whichever timeframe the chosen candidate(s) use — not on every tick.
- **REQ-3.4**: All parameters introduced (thresholds, max hold period,
  stop distance, etc.) shall be exposed as EA inputs.
- **REQ-3.5**: Exit events shall be logged/alerted with symbol, direction
  closed, and which rule triggered the exit.
- **REQ-3.6**: A distinct magic number shall be used for this EA's orders,
  so position scans and closes don't affect trades placed by other EAs or
  manual trades on the same account.

## 6. Open Questions

- Q3.1: Which candidate(s) above should be pursued, refined, or discarded?
- Q3.2: Is a hard stop-loss (Candidate 6) required as a backstop regardless
  of which signal-based exit is chosen, given positions may otherwise have
  no defined risk limit?
- Q3.3: Should exit logic be paired to entry logic (i.e., specific exit
  candidates only apply to trades opened by matching entry candidates), or
  should one exit rule apply uniformly regardless of entry trigger?
