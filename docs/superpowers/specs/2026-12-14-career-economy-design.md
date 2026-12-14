# Career & economy — stage 6 design

*2026-12-14. Implements build-order item "career and economy" (spec §6, §12) of `2026-12-14-redline-garage-design.md`. The owner asked to proceed autonomously: every call here is the designer's and every number is a first balance pass, pinned by a headless career simulation.*

## Intent
Money and time start to matter: you run a small garage, fix customers' cars by day to pay the rent, buy parts and tools, and race at night for prize money. Normal mode can always be climbed out of; hardcore can end.

## Scope (this stage)
- **Title screen:** Continue career · New career (Normal / Hardcore, locked for the save) · Sandbox garage (the free-parts garage as it is today) · Quit. One career slot (`user://career.json`); the sandbox keeps `user://build.json`.
- **Days:** day number and a weekday. Each day has **10 garage hours**. Garage work spends hours: fitting a part (its install hours, min 0.5), taking one off (half), diagnosis tests and replacements (as in stage 5), customer-job work. Tuning is free. Not enough hours left → "Not enough hours left today".
- **Nights:** after the day you either **race** (one event: heads-up, bracket, street 8-wide, or a test-and-tune night) or **rest**. Either way the next day starts: new weather for tonight (shown as the forecast), new job offers, new used-parts offers.
- **Bills every 7th day** (end of Sunday): rent $350, utilities $60, plus the loan's weekly payment.
- **Loans:** borrow in $500 steps up to $8,000 (Normal) / $4,000 (Hardcore); 2 % interest per week added to the balance; weekly payment = 10 % of the balance (min $50, or the rest); repay any amount any time.
- **Broke:**
  - **Normal** — if money is below 0 after bills, a "buyout loan" covers it (the loan may then exceed the limit). Never terminal.
  - **Hardcore** — if money is below 0 after bills and the loan limit can't cover it, the career is **over** (title shows it; the save can't be continued).
- **Starting point:** $4,000, the stock Vortek Stinger GT, no tools, day 1 (Monday).
- **Parts in a career:** you **own** parts (inventory) before fitting them. The PARTS tab fits from inventory; the part taken off goes back to inventory with its wear and any faults of that slot. Parts that need a tool (lift, welder, engine hoist) can't be fitted without it.
- **SHOP tab:**
  - **New parts** at catalogue price.
  - **Used parts:** 4 offers a day, 45–65 % of price, 30–70 % worn, 25 % carry a hidden fault of their slot.
  - **Tools:** lift $2,500 · welder $1,500 · engine hoist $1,000 · dyno $5,000 (the DYNO tab and the dyno pull need it in a career).
  - **Sell** an inventory part for 40 % of its price × (1 − wear); stock parts scrap for $20.
- **JOBS tab (customer repairs, the day job):** 3 offers each morning: a customer's car (stock Vortek) with one hidden fault and a complaint matching its symptoms ("Misfires at high revs", "Down on power", "Cuts out", "Won't hook up", "NOS doesn't work", "Breaks things"). Pay $80–$250 for the labour by difficulty; due in 2 days. Up to 2 jobs accepted at once. On an accepted job you run the same tests (hours only — your tools) and replace parts (you pay the part: $150 stock part); deliver to get paid **plus the right part's cost back**. Delivering a car that isn't fixed pays nothing. A job not delivered by its due day is lost.
- **Race nights cost and pay:**
  - Test & tune: $40 track rental, unlimited solo passes.
  - Heads-up: $50 entry, win $250.
  - Bracket (8): $150 entry; 1st $1,500, 2nd $700, semi-finalists $300.
  - Street 8-wide: $300 buy-in each (pot $2,400): 1st 60 %, 2nd 25 %, 3rd 15 %.
  - Can't afford the entry → refused. Leaving an event early pays nothing for it.
- **CAREER tab:** day, weekday, money, hours left, days to bills and what they'll be, loan (borrow / repay), last 8 money entries, *Rest (end the day)*.
- Online friend races don't pay and don't use days (spec §14.1).

## Not in this stage
Regions, venues, rankings, contracted AI drivers, heat and raids (next stage). Buying other cars, junkyard, classifieds, pink slips, betting, sponsors, staff, garage bays, counterfeit parts.

## Anti-goals checked
- Death spiral: a headless career bot that only does customer jobs must cover the weekly bills with money to spare on Normal (pinned).
- Meaningless money: a bracket win is worth about a week of jobs; a race-car build costs many weeks (pinned).
