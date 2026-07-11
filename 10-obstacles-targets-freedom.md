# Requirements: Obstacles, Targets, Flat Lines & Freedom to Move

## Status
Draft — v0.1 — detailed spec, ready-to-code pending open parameter values

## 1. Purpose

Define the "distance to move" subsystem: how the EA identifies flat lines
(magnets), swing highs/lows, and higher-timeframe obstacles, and how it
decides whether a detected H4 scenario has enough clear room to be worth
taking. This subsystem serves every scenario in file 02.

Core principle: **a valid Ichimoku setup with no room to run is not a
trade.** Price rebalances to flat kijun/SSB (and, over time, to tenkan);
significant swing highs/lows and HTF lines act as support/resistance. The
EA must map these before entering.

All conditions below are written for longs (`Dir = +1`); shorts mirror.

## 2. Flat Line Detection (Magnets)

- **REQ-10.1**: A line (kijun or SSB) on a given timeframe is **flat** when
  its value is unchanged (within `FlatTolerance` points, input, default 0)
  for at least `FlatMinBars` consecutive closed bars (input, per line type):
  - Kijun flat: default `FlatMinBars_Kijun = 5`
  - SSB flat: default `FlatMinBars_SSB = 5`
  - Evaluate on the most recent closed bars, scanning back up to
    `FlatScanDepth` bars (input, default 60).
- **REQ-10.2**: Tenkan is NOT treated as a detectable magnet line
  (it moves too fast); its "natural draw" role is captured implicitly —
  price trading far from tenkan tends to mean-revert. Instead:
  - **Stretch guard**: if `|close − T| > MaxTenkanStretch × ATR` (input,
    default 2.0), the entry is vetoed as over-extended (price is due a
    rebalance to tenkan before continuing).
- **REQ-10.3**: The EA shall maintain, per symbol, a current **magnet map**:
  a list of `{timeframe, lineType(K/SSB), price, flatBarCount, above/below
  current price, distanceInATR}` entries, rebuilt on each new closed bar of
  the respective timeframe (H4 map on H4 close; D1/W1/MN1 maps on their own
  bar closes, cached in between).
- **REQ-10.4**: Timeframes scanned for flat lines: H4, D1, W1, MN1. All
  four feed the obstacle check (§5); H4 and D1 feed magnet-target selection
  (§6).

## 3. Chikou Freedom (`ChikouFree`)

- **REQ-10.5**: Chikou is **free** for a long when, at chikou's chart
  position (current close plotted `Kijun` bars back), there are no candle
  highs within `ChikouClearance × ATR` (input, default 0.5) ABOVE the
  chikou value, scanning `ChikouScanBars` bars (input, default 10) both
  backward and forward from chikou's position (forward = the bars between
  chikou's position and now).
  - Rationale: chikou needs open air; candles just above it are immediate
    resistance to the current move.
- **REQ-10.6**: `ChikouFree` is required by every scenario in file 02
  (it appears explicitly in S1/S5 and via §4 pipeline stage 3 for all).

## 4. Price Freedom (`PriceFree`)

- **REQ-10.7**: Price is **free** when the distance from current close to
  the **nearest obstacle** in the trade direction (per §5) is at least
  `MinRoomToMove × ATR` (input, default 1.5).
- **REQ-10.8**: If no obstacle exists within `ObstacleScanRange × ATR`
  (input, default 6.0), price is unconditionally free and the target
  defaults per §6.

## 5. Obstacle Map (multi-timeframe)

- **REQ-10.9**: For a long, an **obstacle** is any of the following located
  ABOVE current price:
  1. Flat kijun or flat SSB on H4, D1, W1, or MN1 (from the magnet map,
     REQ-10.3) — note: a flat line above price is BOTH a magnet (attracts
     price toward it) and an obstacle (price stalls there). Resolution:
     it is a **target**, not a veto, if far enough (≥ `MinRoomToMove`);
     it is a **veto** if closer than `MinRoomToMove`.
  2. Cloud boundary on D1, W1, or MN1 (price under a HTF cloud bottom =
     hard resistance overhead). H4 cloud is already handled by scenario
     logic in file 02.
  3. Significant swing high on H4 or D1 (per §7). W1/MN1 swings optional
     (input `UseHTFSwings`, default false — they are usually too far away
     to matter at H4 trade scale, but the option exists).
  4. Non-flat kijun on D1/W1/MN1 when within `MinRoomToMove` (a HTF kijun
     just overhead is resistance even when not flat; weight below).
- **REQ-10.10**: Obstacles carry a **weight** by timeframe:
  MN1 > W1 > D1 > H4. Within `MinRoomToMove`:
  - MN1/W1 obstacle → hard veto of the entry.
  - D1 obstacle → veto by default; input `AllowNearD1Obstacle`
    (default false) can downgrade to size-reduction instead (see 04).
  - H4 obstacle (swing high) → not a veto; becomes the target if it
    provides ≥ `MinRoomToMove`, else veto.
- **REQ-10.11**: The full obstacle evaluation (including which obstacle
  vetoed or was chosen as target, its timeframe, and distance in ATR)
  shall be logged for every entry attempt (ties into 02 REQ-2.6/2.8).

## 6. Target Selection

- **REQ-10.12**: On a validated entry, the EA shall record a **target**
  (used for take-profit placement if enabled, R:R calculation, and exit
  logic hooks in file 03): the nearest of —
  1. Nearest H4/D1 flat-line magnet above price at ≥ `MinRoomToMove`
  2. Nearest significant H4 swing high above price at ≥ `MinRoomToMove`
  3. If neither exists within `ObstacleScanRange`: open-ended (no TP;
     exit rules in file 03 manage the trade)
- **REQ-10.13**: Whether the target is placed as an actual broker TP order
  or only tracked internally is an input (`UseHardTP`, default false —
  exit conditions in file 03 govern by default).

## 7. Significant Swing High/Low Detection

- **REQ-10.14**: A bar is a **swing high** when its high is strictly
  greater than the highs of `SwingStrength` bars on each side (fractal
  definition; input, default 3 → a 7-bar fractal). Mirror for swing lows.
- **REQ-10.15**: A swing is **significant** when its prominence — the
  distance from the swing high down to the highest intervening low between
  it and the nearest equal-or-higher prior swing — is ≥
  `SwingProminence × ATR` (input, default 1.0). This filters micro-swings.
- **REQ-10.16**: Swings are detected on closed bars only, scanning back
  `SwingScanDepth` bars (input, default 100 on H4, 50 on D1), and stored
  in the per-symbol obstacle map with their timeframe.
- **REQ-10.17**: A swing level is **consumed** (removed from the map) once
  a bar on its own timeframe CLOSES beyond it by `SwingBreakBuffer × ATR`
  (input, default 0.1) — a broken swing high is no longer resistance
  (it may later be re-added as support logic if file 03 wants it; out of
  scope here).

## 8. Interaction with HTF Alignment (file 01)

- **REQ-10.18**: HTF alignment (01 REQ-1.5) and HTF obstacles (§5) are
  independent checks that BOTH apply. Example: MN1/W1/D1 all bullish-
  aligned, H4 fires S1, but a flat D1 SSB sits 0.8×ATR overhead → entry
  vetoed despite full alignment. This is the "H4 might be clear but a
  daily line is acting as resistance" case, explicitly required.

## 9. Open Questions

- Q10.1: Confirm default values for all distance inputs (`MinRoomToMove`,
  `ChikouClearance`, `MaxTenkanStretch`, etc.) — the defaults above are
  starting points for forward-testing, not validated numbers.
- Q10.2: Round numbers (e.g., 2400.00, 2450.00 on Gold) also act as
  magnets/obstacles — include them in the obstacle map (input-driven
  interval, e.g., every $50), or leave out for v1?
- Q10.3: Should obstacle distance use ATR multiples (as specced) or fixed
  points for Gold specifically? ATR adapts to volatility; fixed points are
  simpler to reason about on a single instrument.
- Q10.4: REQ-10.10 D1 handling — confirm hard veto vs. size-reduction
  preference.
