# Requirements: H4 Entry Scenarios — Ichimoku Scenario Catalog

## Status
Draft — v0.3 — detailed spec, ready-to-code pending open parameter values

## 1. Purpose

Define ALL valid H4 entry scenarios the EA shall recognize, not just the
primary breakout. Every scenario shares the same pipeline:

```
1. Higher-timeframe context check (MN1 → W1 → D1)      [see 01, and 10 §5]
2. H4 scenario detection (this file, §4)
3. Freedom-to-move check (chikou free + price free)     [see 10 §3–4]
4. Target & obstacle validation (distance to move)      [see 10 §5–6]
5. Session timing gate (London/NY H4 bars only)         [see 11]
6. Position sizing & order placement                    [see 04]
```

A scenario only produces an entry if ALL pipeline stages pass. Each stage
is independently testable — implement and unit-test them as separate
functions.

## 2. Definitions (shared vocabulary, used by all scenarios)

All evaluations use the **last closed H4 bar** (shift 1) unless stated.

| Term | Definition |
|---|---|
| `T` | Tenkan-sen value at the evaluated bar |
| `K` | Kijun-sen value at the evaluated bar |
| `SSA`, `SSB` | Senkou Span A / B at the evaluated bar (cloud at price) |
| `CloudTop` / `CloudBot` | `max(SSA,SSB)` / `min(SSA,SSB)` at price's position |
| `Chikou` | Close of evaluated bar, plotted `Kijun` bars back |
| `ChikouFree` | Chikou has clear space per 10 §3 |
| `PriceFree` | Price has clear space to target per 10 §4 |
| `RejectionCandle` | Candle pattern per §3 below |
| `Dir` | Candidate trade direction: +1 long, -1 short, from HTF context |
| `ATR` | ATR(14) on H4, used for all distance thresholds |

All conditions below are written for `Dir = +1` (long). Shorts are exact
mirrors (above↔below, high↔low, CloudTop↔CloudBot).

## 3. Rejection Candle Definition

- **REQ-2.1**: A bullish rejection candle at a level `L` (kijun, tenkan, or
  cloud boundary) is defined as, on the last closed H4 bar:
  - `low <= L + RejectTouchBuffer` (the bar touched or pierced the level;
    buffer in points, input, default 0), AND
  - `close > L` (closed back above the level), AND
  - at least one of:
    - **Pin bar**: lower wick ≥ `PinWickRatio` × candle range (input,
      default 0.5) and close in upper `PinCloseZone` fraction of range
      (input, default 0.33), OR
    - **Bullish engulfing**: bar's body engulfs the prior bar's body and
      closes above prior bar's open.
- **REQ-2.2**: Pattern parameters (`RejectTouchBuffer`, `PinWickRatio`,
  `PinCloseZone`) are EA inputs, not hardcoded.

## 4. Scenario Catalog

Each scenario has an ID, trigger conditions, and notes. The EA shall
implement scenario detection as a function returning the scenario ID (or
none), so logs/alerts always state WHICH scenario fired.

### S1 — Full Breakout (primary scenario)
All of:
- `close > T` AND `close > K` AND `close > CloudTop`
- `Chikou > ` all of: tenkan, kijun, CloudTop **at chikou's chart position**
- `Chikou` clear of price candles at its position (`ChikouFree`, 10 §3)
- This bar is a **transition**: the previous closed H4 bar did NOT satisfy
  all of the above (fresh breakout, not stale alignment)

### S2 — Kijun Bounce
Trend continuation entry on pullback to kijun:
- HTF context aligned long (pipeline stage 1)
- `close > CloudTop` (price still above cloud — pullback, not reversal)
- Rejection candle at `K` per §3
- `Chikou > Chikou-position candles` (ChikouFree) — chikou need NOT be
  above its tenkan/kijun/cloud for this scenario; it only needs clear
  space to move

### S3 — Tenkan Bounce
Shallower pullback variant:
- Same as S2 but rejection candle at `T` instead of `K`
- Additional guard: `T > K` (tenkan above kijun — momentum structure still
  intact; a tenkan bounce with tenkan below kijun is not valid)

### S4 — Cloud Bounce (Kumo support)
Deeper pullback into the cloud:
- HTF context aligned long
- Bar's low entered the cloud (`low <= CloudTop`) but `close > CloudTop`
  (rejected back out), OR rejection candle at `CloudTop` per §3
- `SSB` flat at/below the touch point strengthens this signal (flat SSB =
  strong support, see 10 §2) — flag in logs when present but do not
  require it

### S5 — Cloud Breakout (fresh kumo exit)
Emergence from consolidation:
- Previous closed bar: `close` inside cloud (`CloudBot <= close <= CloudTop`)
  or below it
- Current closed bar: `close > CloudTop`
- `Chikou` free per 10 §3 (chikou may still be near candles after
  consolidation — this check matters most here)
- No requirement that price is above T/K at this moment (it usually will
  be, but the cloud exit is the event)

### S6 — Flat-Line Magnet Continuation
Price gets pulled toward a flat kijun/SSB ABOVE current price (magnet as
target, see 10 §2):
- HTF context aligned long
- A qualifying flat line (H4 or D1 kijun/SSB, per 10 §2) exists ABOVE
  price at distance ≥ `MinMagnetDistance` (input, in ATR multiples,
  default 1.0) and ≤ `MaxMagnetDistance` (default 4.0)
- Any of S1–S5 trigger conditions also present (S6 is a target-selection
  overlay, not a standalone trigger — it upgrades confidence/size, see
  open question Q2.4)

- **REQ-2.3**: Scenario detection shall evaluate in priority order
  S1 → S5 → S2 → S4 → S3 and return the first match (S1 strongest signal;
  order configurable via input if needed later).
- **REQ-2.4**: Each scenario shall be individually enable/disable-able via
  boolean EA inputs (`EnableS1` … `EnableS5`, `EnableS6Overlay`), so live
  testing can isolate scenarios.
- **REQ-2.5**: One entry per scenario trigger; no re-entry on the same
  scenario for the same symbol until an exit has occurred AND a new
  trigger forms (state machine per file 05).

## 5. Pipeline Integration Requirements

- **REQ-2.6**: Stage order is fixed: HTF context → scenario → freedom →
  target/obstacle → session → sizing. A failure at any stage aborts the
  entry and logs the stage + reason (e.g.,
  `"S2 detected but vetoed: D1 flat kijun overhead at 1.2×ATR"`), so live
  behavior is fully auditable.
- **REQ-2.7**: HTF context (stage 1) required state: MN1, W1, D1 alignment
  per file 01 REQ-1.5. Note the interaction with file 10 §5: even with
  aligned HTF, individual HTF lines/swings can still be obstacles — both
  checks apply.
- **REQ-2.8**: All scenario detections, including vetoed ones, shall be
  loggable at a verbose level (input `VerboseScenarioLog`, default true
  during forward-testing) for strategy evaluation.

## 6. Open Questions

- Q2.1: Confirm scenario priority order in REQ-2.3.
- Q2.2: For S2/S3/S4 (bounce scenarios), should chikou additionally be
  required above its tenkan/kijun (stricter), or is ChikouFree alone
  sufficient as specced?
- Q2.3: Should S5 (cloud breakout) require a minimum cloud thickness at
  the breakout point (thin cloud = weak signal)?
- Q2.4: Should S6 (magnet overlay) increase position size / confidence
  tier, or only affect target selection?
- Q2.5: Are there additional scenarios to add (e.g., kumo twist entry,
  chikou-cross-of-price entry as standalone)?
