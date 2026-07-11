# Requirements: Symbol List (Gold Only)

## 1. Purpose

Define the instrument(s) this EA trades. Scope is Gold only, across the
broker-specific symbol name variants likely to be encountered.

## 2. Symbol List

```
Symbols = "XAUUSD,GOLD,GOLDm#"
```

- **REQ-7.1**: The EA shall support exactly these three Gold symbol name
  variants as the default/configured input: `XAUUSD`, `GOLD`, `GOLDm#`.
  These represent the same underlying instrument under different broker
  naming conventions — not three separate instruments to diversify across.
- **REQ-7.2**: The symbol list shall remain a configurable input (not
  hardcoded), so the correct variant(s) for a given broker can be selected
  or adjusted without recompiling.
- **REQ-7.3**: In normal deployment, only the single symbol name matching
  the connected broker's naming convention is expected to be active at a
  time. The three-variant list exists to make the EA portable across
  brokers, not to run all three concurrently on one account.

## 3. Requirements

- **REQ-7.4**: The EA shall parse the comma-separated symbol input, trim
  whitespace, and validate each via `SymbolSelect`, skipping any symbol not
  available on the connected broker.
- **REQ-7.5**: A maximum symbol count constant can be small (e.g., 5) given
  the fixed, narrow scope — no need to size for a large multi-instrument
  list.
- **REQ-7.6**: If more than one of the three variants happens to be valid
  and selected simultaneously on a given broker, each shall still be
  tracked independently for state, alignment, and gating — but confirm
  whether this is actually desired (see Open Questions) or whether the EA
  should enforce single-symbol operation.

## 4. Open Questions

- Q7.1: Confirm whether the EA should only ever trade one Gold symbol per
  deployment (recommended — pick the variant matching the broker), or
  whether concurrent multi-variant operation is intentional.
- Q7.2: Should the EA auto-detect which of the three variants is available
  on the connected broker at `OnInit()` rather than relying on manual input
  configuration?
- Q7.3: Confirm sufficient MN1/W1 history is available for whichever Gold
  symbol variant is used (per REQ-1.7/REQ-1.8 in `01-timeframe-alignment.md`)
  — history depth can vary by broker even for the same underlying
  instrument.
