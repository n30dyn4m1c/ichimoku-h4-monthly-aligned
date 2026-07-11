# Investment Plan & Fee Structure — Family Capital

## Status
Draft — v0.1 — for review

## 1. Purpose

Define how family members can deposit capital to be traded by the EA, how
returns are tracked and reported, and what (if any) fee/commission
structure applies as balances scale. Scope assumes individual contributions
under $500 initially, family/trusted relationships (not public solicitation
or strangers).

## 2. Legal & Regulatory Considerations — Read First

**This section is informational, not legal advice. Verify with a
professional before accepting any third-party capital.**

- **REQ-9.1**: Confirm, before accepting any money, whether trading
  other people's funds and charging a performance-based fee requires
  registration or licensing in your jurisdiction. In the US, for example,
  trading forex/CFDs on behalf of others for compensation can implicate
  CFTC/NFA Commodity Trading Advisor (CTA) or Commodity Pool Operator (CPO)
  rules; other jurisdictions have their own equivalents. "Family" and
  "small amounts" do not automatically exempt this — exemptions (if any)
  depend on specifics like number of participants, relationship, and
  whether a fee is charged.
- **REQ-9.2**: Confirm whether your broker's terms of service permit
  trading third-party funds through a single account, or whether each
  family member legally needs their own account in their own name (see
  Section 3, Option A vs. B).
- **REQ-9.3**: Confirm tax treatment: any fee/commission you charge is
  likely taxable income to you; profit distributions to family members may
  have their own tax implications for them. This should be resolved with
  an accountant, not assumed.
- **REQ-9.4**: A basic written agreement is strongly advisable even among
  family — covering: how funds are deposited/withdrawn, how the EA works
  (in plain terms), that losses are possible, the fee structure, and how
  disputes/withdrawal requests are handled. This protects both you and
  them, and prevents "I thought it was guaranteed" misunderstandings
  later.

## 3. Account Structure Options

### Option A — Individual Sub-Accounts (recommended starting point)
Each family member opens their own MT5 account (or sub-account, if the
broker supports it) in their own name; you attach the EA to each account
individually or manage them via a signal/copy-trading tool.
- Pros: no commingling of funds, clean legal ownership, each person can
  withdraw independently, no pooled-fund regulatory questions.
- Cons: more accounts to manage/monitor; EA needs to run per-account or via
  a copy/signal mechanism; each account needs its own minimum viable
  balance for the EA's position sizing to make sense at all (see Section 4
  — a $100–$500 account may be too small for meaningful lot sizing).

### Option B — Pooled Account
All family capital sits in a single account you control, with internal
bookkeeping tracking each person's share.
- Pros: simpler EA operation (one account, one set of trades), easier to
  hit meaningful position sizes sooner.
- Cons: commingled funds are the classic trigger for "pooled investment
  vehicle" regulatory scrutiny even among family; withdrawal/allocation
  bookkeeping is entirely on you and must be scrupulous; a loss affects
  everyone proportionally with no individual control.

**Decision needed**: Option A is lower legal/administrative risk and is the
default recommendation until REQ-9.1 is resolved. Confirm before proceeding
with Option B.

## 4. Minimum Viable Contribution

- **REQ-9.5**: Confirm a practical minimum deposit per person, driven by
  the EA's position sizing requirements (see `04-risk-position-sizing.md`)
  and typical Gold contract/lot minimums at the broker — not an arbitrary
  number. A $50 contribution may be too small to place even a single
  minimum-lot Gold trade with sane risk exposure; this should be checked
  against actual broker specs (margin requirement per 0.01 lot on
  XAUUSD/GOLD) before advertising a minimum to family.

## 5. Fee / Commission Structure — Options

No single number is "correct" here; below are common structures used in
similar contexts, with trade-offs. Pick one (or a hybrid) and adjust rates
to your comfort level — these are illustrative ranges, not recommendations.

### Option 1 — Performance Fee Only (no management fee)
You take a percentage of **profit only**, nothing if the account is flat or
down. Common range in the wider industry: 10%–30% of net profit.
- Pros: aligned incentives (you only get paid if they make money);
  simplest to explain to family; no fee eats into a small starting balance
  during a slow start.
- Cons: no compensation for time/effort during flat or losing periods.
- **High-water mark strongly recommended**: only charge on *new* profit
  above the previous highest account value, so a loss followed by a
  recovery back to breakeven doesn't get charged again.

### Option 2 — Flat Management Fee Only
A fixed periodic fee (e.g., monthly), regardless of performance — flat
dollar amount or a small percentage of balance (e.g., 1%–2% annualized).
- Pros: predictable income for you; simple bookkeeping.
- Cons: charging a fee on a losing account to family is a harder
  conversation than a profit-based fee; on sub-$500 balances a percentage
  fee may round to a trivial or awkward dollar amount.

### Option 3 — Hybrid (small management fee + performance fee)
E.g., a small flat monthly fee to cover time/oversight, plus a smaller
performance cut than Option 1 alone (e.g., 5%–15% of profit + a nominal
monthly fee).
- Pros: some baseline compensation even in flat periods, lower performance
  cut than a pure performance model.
- Cons: more moving parts to explain and track.

### Option 4 — No Fee Initially, Formalize Later
Given the small dollar amounts (<$500) and family relationships, a
reasonable starting posture is: no fee at all until balances/results
justify formalizing one, revisited explicitly once REQ-9.1 (regulatory
question) and REQ-9.6 (scaling trigger) are resolved.
- Pros: avoids the legal/tax questions in Section 2 entirely at this
  stage; lets you prove the EA works before charging anyone anything.
- Cons: no compensation now; requires a later conversation to introduce
  fees, which can feel like a bigger ask after the fact than agreeing to
  it upfront.

## 6. Scaling Triggers

- **REQ-9.6**: Define the balance or track-record threshold at which the
  fee structure (if deferred per Option 4) gets formalized — e.g., a
  minimum number of months of live results, a minimum pooled/aggregate
  balance, or simply "before accepting the next new depositor."
- **REQ-9.7**: Define whether the fee structure changes as balances grow
  past $500, $1,000, $5,000 etc. — e.g., a lower performance percentage at
  higher balances (economies of scale), or a flat structure regardless of
  size.

## 7. Reporting & Transparency

- **REQ-9.8**: Each contributor should receive regular, simple statements:
  starting balance, ending balance, trades taken (or at minimum P/L
  summary), and any fee deducted for the period. This can be manual
  initially (a shared spreadsheet) rather than requiring new tooling.
- **REQ-9.9**: Define withdrawal terms clearly upfront: how much notice is
  needed, whether withdrawals are allowed mid-cycle or only at period end,
  and how partial withdrawals affect open positions if using Option B
  (pooled account).

## 8. Risk Disclosure (recommended regardless of legal requirement)

- **REQ-9.10**: Even informally, family contributors should understand in
  writing: this is discretionary/algorithmic trading, losses are possible
  including loss of the full deposited amount, past EA performance
  (backtested or live) does not guarantee future results, and Gold/CFD
  trading carries leverage risk.

## 9. Open Questions

- Q9.1: Has the regulatory question in REQ-9.1 been checked with a
  professional? (Blocks everything else in this document from being
  finalized.)
- Q9.2: Option A (individual sub-accounts) or Option B (pooled)?
- Q9.3: Which fee structure (1–4) and at what rate(s)?
- Q9.4: What minimum contribution makes sense given actual Gold lot/margin
  requirements at your broker?
- Q9.5: What's the trigger point to formalize/revisit fees as balances or
  participant count grow?
