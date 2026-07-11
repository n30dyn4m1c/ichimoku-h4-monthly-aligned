# Requirements: MN1 → W1 → D1 → H4 Alignment

## 1. Purpose

Define how "alignment" is determined on each timeframe and how the four
timeframes combine into a trend-context read.

## 2. Timeframe Set

```
TF_COUNT = 4
tfs[] = { PERIOD_MN1, PERIOD_W1, PERIOD_D1, PERIOD_H4 }
IDX_H4 = 3   // fastest timeframe — drives entry trigger and bar gating
```

- **REQ-1.1**: The EA shall evaluate Ichimoku alignment on exactly these four
  timeframes, in this order (highest to lowest).
- **REQ-1.2**: Indicator handles for all four timeframes shall be created per
  symbol at `OnInit()`, e.g. `ich[MAX_SYMS][4]`.

## 3. Per-Timeframe Alignment Test

- **REQ-1.3**: On a given timeframe, alignment is bullish when:
  - The last closed bar's close is above tenkan, kijun, and both senkou
    spans (cloud), **and**
  - The chikou span value is above tenkan, kijun, and cloud at chikou's own
    chart position (`Kijun` periods back).
  - Bearish is the mirrored condition (all "below").
  - Returns `1` (bullish), `-1` (bearish), or `0` (no alignment).
- **REQ-1.4**: `Tenkan`, `Kijun`, `SenkouB` input parameters are shared
  across all four timeframes unless a later decision calls for
  per-timeframe Ichimoku settings.

## 4. Full-Stack Alignment Test

- **REQ-1.5**: A combined alignment check shall return a common direction
  only if MN1, W1, and D1 all return the same non-zero direction. This is
  treated as trend context.
- **REQ-1.6**: Whether H4 itself must also match this direction as a
  precondition (separate from the breakout trigger logic in
  `02-entry-conditions.md`) is to be defined there — this file defines the
  alignment test only, not how it's combined into an entry signal.

## 5. Data Requirements

- **REQ-1.7**: Each timeframe's rate/buffer calls require enough history to
  cover `Kijun` (default 26) plus the chikou offset. On Monthly, this means
  roughly `2 * Kijun` months (~4+ years) of history available from the
  broker. Verify broker/history depth supports this on MN1 and W1 before
  deployment.
- **REQ-1.8**: If insufficient bars are available on any of the four
  timeframes (e.g., limited MN1 history), that timeframe shall be treated
  as "no alignment" (`0`) rather than causing an error.

## 6. Open Questions

- Q1.1: Should MN1/W1 alignment be recalculated every H4 bar (simplest,
  cheap since these timeframes change rarely), or cached and only
  recalculated when a new Monthly/Weekly bar closes?
- Q1.2: Should alignment require the cloud itself to be a minimum thickness,
  or any color/direction condition, or is the stacking test in REQ-1.3
  sufficient on its own?
