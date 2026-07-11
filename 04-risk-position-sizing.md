# Requirements: Risk / Position Sizing

## 1. Purpose

Define how many orders and what lot size are used per entry signal.

## 2. Requirements

- **REQ-4.1**: Position sizing shall be equity-tiered — larger account
  equity maps to a defined order count and lot size per signal. The
  specific tiers/thresholds are to be defined (see Open Questions).
- **REQ-4.2**: `SetExpertMagicNumber()` shall be set to this EA's own
  distinct magic number before any orders are placed.
- **REQ-4.3**: Whether orders are placed with no fixed stop-loss/take-profit
  or with defined levels depends on the outcome of exit-condition scoping
  (see `03-exit-conditions.md`, Candidate 6 — hard structural stop).
- **REQ-4.4**: If multiple orders are placed per signal (a batch), position
  state shall be considered "open" for the symbol if at least one order in
  the batch fills successfully, rather than requiring the full batch to
  fill.

## 3. Open Questions

- Q4.1: Define the equity tiers and corresponding order count / lot size
  (a table, a formula, or a fixed single-order-per-signal approach — all
  on the table).
- Q4.2: Should position count or size scale with the strength/number of
  entry conditions confirming (see `02-entry-conditions.md`), or stay
  purely equity-tiered?
- Q4.3: Should sizing account for volatility (e.g., ATR-based lot sizing)
  given this EA trades higher timeframes with potentially larger average
  moves per trade than a fast scalping EA?
