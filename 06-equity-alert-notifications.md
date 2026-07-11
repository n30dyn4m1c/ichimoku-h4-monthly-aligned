# Requirements: Equity Alert / Weekly Profit-Withdrawal Reminder

## 1. Purpose

Define a weekly equity-check-and-alert feature: on a configured day, if
account profit over a baseline exceeds a threshold, alert with a suggested
withdrawal amount.

## 2. Requirements

- **REQ-6.1**: The EA shall track a baseline equity value, stored
  persistently (e.g., account-scoped global variable), resettable via an
  input flag.
- **REQ-6.2**: On a configured day of the week, if current equity minus
  baseline equity exceeds a minimum profit threshold, the EA shall alert
  with the profit amount and a suggested withdrawal amount (a configurable
  percentage of the profit).
- **REQ-6.3**: The alert shall fire at most once per calendar day, guarded
  by a stored last-alert-day value.
- **REQ-6.4**: Alerts shall be delivered via terminal `Alert()` and,
  optionally, push notification (configurable input).
- **REQ-6.5**: Relevant inputs: minimum profit trigger, withdrawal
  percentage, check day of week, baseline reset flag, push notification
  toggle.

## 3. Gating

- **REQ-6.6**: The equity check shall be evaluated on a new closed bar of a
  defined "clock" timeframe — H4 or Daily are both reasonable given the
  once-per-day self-guard in REQ-6.3 makes the choice functionally
  equivalent. Default to H4 unless there's a reason to prefer Daily.

## 4. Open Questions

- Q6.1: H4-gated or Daily-gated equity check?
- Q6.2: Should the withdrawal suggestion account for open floating
  profit/loss, or realized equity only?
