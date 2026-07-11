# Consolidated Open Questions & Decisions Log

Use this file as the single source of truth for decisions once made — copy
resolved answers back into the relevant requirement file and mark it
resolved here too.

| # | Question | Source File | Answer | Status |
|---|---|---|---|---|
| Q1.1 | Recompute MN1/W1 alignment every H4 tick, or cache until new bar? | 01 | | Open |
| Q1.2 | Any cloud-thickness or other extra condition for alignment? | 01 | | Open |
| Q2.1 | Confirm scenario priority order (S1→S5→S2→S4→S3) | 02 | | Open |
| Q2.2 | Bounce scenarios (S2/S3/S4): require chikou above its T/K too, or ChikouFree only? | 02 | | Open |
| Q2.3 | S5: minimum cloud thickness required at breakout? | 02 | | Open |
| Q2.4 | S6 magnet overlay: affects sizing or target selection only? | 02 | | Open |
| Q2.5 | Additional scenarios (kumo twist, chikou-price cross)? | 02 | | Open |
| Q3.1 | Which exit candidate(s) to pursue/refine/discard? | 03 | | Open — expanding |
| Q3.2 | Hard stop-loss required as backstop? | 03 | | Open |
| Q3.3 | Should exit rule depend on which entry candidate triggered the trade? | 03 | | Open |
| Q4.1 | Equity tiers / order count / lot size definition | 04 | | Open |
| Q4.2 | Should size scale with entry-condition confirmation strength? | 04 | | Open |
| Q4.3 | Volatility-based (ATR) sizing? | 04 | | Open |
| Q5.1 | Restart recovery default for transitional entry-tracking state | 05 | | Open |
| Q6.1 | Equity alert gated off H4 or Daily bar close? | 06 | | Open |
| Q6.2 | Withdrawal suggestion: floating P/L included or realized only? | 06 | | Open |
| Q7.1 | Confirmed symbol list for this EA? | 07 | | Open |
| Q7.2 | Warn on insufficient MN1/W1 history at OnInit, or fail silently? | 07 | | Open |
| Q7.3 | Restrict symbol list to those with sufficient history depth? | 07 | | Open |
| Q9.1–9.5 | Investment plan: regulatory check, account structure, fee model, minimums, scaling trigger | 09 | | Open |
| Q10.1 | Validate default distance parameters (MinRoomToMove, ChikouClearance, MaxTenkanStretch, ...) | 10 | | Open |
| Q10.2 | Include round-number levels (e.g., $50 intervals on Gold) as magnets/obstacles in v1? | 10 | | Open |
| Q10.3 | Distances in ATR multiples or fixed points for Gold? | 10 | | Open |
| Q10.4 | Near-D1-obstacle: hard veto or size reduction? | 10 | | Open |
| Q11.1 | Evaluate on close of 12:00/16:00 bars, or enter at their open? | 11 | | Open — consequential |
| Q11.2 | Broker DST behavior vs. fixed 12:00/16:00 hours | 11 | | Open |
| Q11.3 | Exclude Friday 16:00 bar (weekend gap risk)? | 11 | | Open |

## How to use this file

1. Go through each requirement file in order (00 → 07).
2. Entry (`02`) and exit (`03`) conditions are still in active expansion —
   add new candidates directly to those files as they come up, then log new
   questions here.
3. For each other file's open questions, pick an answer or propose a scope
   change.
4. Update the row here with the answer and flip status to `Resolved`.
5. Once entry/exit candidates are narrowed and all other rows resolved,
   this becomes the changelog for the first implementation pass.
