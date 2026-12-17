# Reviews of 0.18 (EGM and ECC), 2026-12-17

Four reviewers read the assembled 0.18 (0.16's engine room and breakdowns, 0.17's cars, 0.18's lanes, grudge nights and Road Week):
logic where the features meet, gameplay and money, security of the friends' server and the web page, and the screens with the ECC
accessibility checklist. They read code; the screens reviewer also drew screens with `tools/preview.ps1`.

## Logic: found and fixed (both versions where 0.16 has the feature)

| What | Fix |
|---|---|
| A grudge deal was made with the car turned down and raced turned up (also for pink slips) | the talk keeps the car's time; quicker by 0.04 s or more and they talk again |
| A grudge deal died after saving and loading (order of the parts) | the car is known by its slots in a fixed order |
| New Game+ during Road Week lost the tools left at home | refused until you are home |
| Road Week took a car with a ruined engine or a snapped axle | refused at sign-up, the car stays laid up in the morning until a part is fitted or the week is given up |
| No breakdowns on grudge nights | as on every street night |
| The lane card swallowed the animal | the animal of the event is kept when the race is set up again |
| Road Week passes counted as lost races on grudge night; New Game+ remembered the old career | left out; races carry their round |
| Vortek Longnose carried engine parts at the wrong end | it is one of the heavy-tailed cars |
| Closing the game before the line saved the pot | the pot is saved with the night |
| Hoses mended a dead turbo on the road | only small faults, and plugs |
| No animals on test drives after a test night; a test drive dropped tonight's driver | reset; the driver comes back |
| Friends' rooms took a car in pieces or impounded | refused |
| "Launch after launch" never counted in events | it does |
| Electric cars cooled down in long events | they have no engine heat |

Tests: `tests/unit/test_seams.gd`.

## Security: found, fixed on branch fix16-server

Stake results without a limit, races of computer drivers on the main thread, the flood limit counted too late, a full notebook too big
for a stake, the preview recognised only by its address and on the real friends' server, names and disk open to strangers, the
breakdown setting not shown to the other player, small limits (torque and boost by gear, honours), backups of the players' file, the
admin page. Nothing let one player take another's car, money or career, and no secret was found in the repository.

## Screens: found, fixed on branch helper18-screens

Focus lost in Settings, focus and selection looking the same, a rev counter that ended at 7,500 rpm, the rival card's button below
the window, glossary and pit stop without keyboard or gamepad, little time and no key named for an animal, a hint over the
thermometer, the notebook hidden behind the dyno, "Use this tune" without a way back, two keys held together, Road Week's "Sleep"
without asking, four part slots below the window, and smaller things. Good and kept: contrast, figures for every risk, breakdowns
told three ways, keys for keyboard, mouse and gamepad.

## Gameplay and money

See [2026-12-17-gameplay-review.md](2026-12-17-gameplay-review.md). Those changes go into the preview 0.19 for the owner to judge.
