---
"@mj-biz-apps/orders-entities": patch
"@mj-biz-apps/orders-core-entities-server": patch
---

Add exact `Decimal.js` financial calculation engines and the Order → Deferred-Revenue schedule bridge:

- **`decimal-money.ts`**: `MoneyDecimal` (40-digit fixed precision), `allocateExactMoney` / `allocateExactMoneyDecimal` (largest-remainder penny-conserving allocation for positive and negative totals), exact rounding/sum/subtraction helpers, and UTC leap-year-aware calendar day counting (`countUtcDaysInclusive`, `countUtcDaysHalfOpen`, `addUtcDays`, `addUtcMonths`, `countUtcMonthSpan`).
- **`subscription-proration.ts`**: `calculateSubscriptionProration` supporting `'daily-actual'` (leap-year Feb 29 aware), `'daily-365'`, and `'monthly-equal'` conventions across mid-term upgrades, downgrades, cancellations (with optional minimum-retained days/amount and cancellation fees), seat/quantity changes, and penny-conserving multi-line bundle allocation.
- **`deal-valuation-schedule.ts`**: `buildExactInstallmentSchedule` (supporting `'Monthly' | 'Quarterly' | 'SemiAnnual' | 'Annual' | 'Custom'` cadences, custom weights, upfront deposits, and `ScheduleRowDraft` compatibility), exact ACT/365F `calculateDealXnpv` and hybrid Newton-Raphson + Brent `calculateDealXirr`, and `compareUpfrontVsInstallments` (including exact break-even upfront discount %, implied financing APR, and effective discount yield).
- **`deferred-revenue-bridge.ts` & `DeferredRevenueBridge.ts`**: `buildOrderDeferredRevenueBridge` producing penny-balanced Accounting ASC 606 Deferred Revenue release JE drafts, FP&A cash-flow forecast lines, and deferred-revenue roll-forwards, plus server-side `VerifyRevRecScheduleExact`, `BuildBridgeFromRevRecSchedule`, and `BuildOrderBridgeFromLines` adapters aligned with `RevenueRecognition.ts` and `PaymentScheduleBehavior.ts`.
