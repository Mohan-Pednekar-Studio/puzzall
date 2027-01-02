# Journey and Odyssey
One tab evolves with earned exploration: Inception → Probe → Expedition →
Traverse → Voyage → Odyssey. Its route and accessibility identity never change.
The Atlas opens previously discovered regions without preselecting a planet.

V3 nests landing sites in planets, planets in systems, systems in galaxies,
galaxies in clusters, and clusters in a Cosmos. Discovering multiple Cosmoi
reveals the Multiverse. Each generated Cosmos has four to six galaxies across
two clusters. Each galaxy has a deterministic 4–6 hour weighted puzzle budget,
variable systems/stars/planets/site counts and all five difficulties. The full
Cosmos therefore targets roughly 16–36 active hours, or about two to three
months at 20 minutes a day. These are calibration estimates, not time locks.
The original map, historic weekly V1 and already-created V2 voyages retain
their exact pack identifiers, seeds, completion, access, and save data.

Complete each required site in a system to open the next. Complete the genuine
prefix of galaxies to enter the next galaxy immediately; the next Cosmos
requires all its galaxies and all required landing sites to be solved, plus
seven elapsed days from the original Cosmos start. No calendar segments or
backlog. Every reached map remains playable. The optional Anomaly is a separate
seeded Cosmic puzzle revealed only after a full map; it uses ordinary mastery,
entitlements and Photon attempt costs and is never required for progression.

Each landing earns a unique relic fragment. Completing a planet earns its
relic and board skin, a system its chart fragment and Badge of Honor, a galaxy
its theme and hidden destination, a cluster its animated theme and title, and
a Cosmos its trophy. Completing multiple V3 Cosmoi grants prestige honors and
regalia. Deterministic grant IDs are persisted in the same save/acknowledged
canonical transition as the solve, including old genuine discovery progress.
No replay or repeated grant creates currency. The Hall of Fame shows earned
discoveries, achievements and verified League podiums; cosmetic equipment and
skies never change ranked play. All new cosmetics are earned, not sold.

Existing earned Photon balances and V2 final-solve reward receipts are retained.
A legacy active V2 final solve still grants its original 50 earned Vault Photons
once; new V3 progression grants collectibles instead. Existing attempt,
eligibility, manual Vault refill and payment rules do not change. Explicit
progress reset preserves earned honor records and existing wallet receipts.
The dev chapter preview writes only the isolated developer save; it never
credits the Vault or reports to Game Center.

## Discovery (internal builds)

Odyssey discovers; Atlas revisits. `OdysseyDiscovery` (PuzzleCore) is the whole model.
Six families are discovered from the start: Sudoku, Latin Square, Nonogram, Maze, Eight
Queens and Tower of Hanoi. Every other released family is a destination on the frontier,
on one of five rings, led to by one or more nearer families. It is charted once any one of
those is discovered and the ring's gate is met. A mastery mark is one difficulty, from the
calibrated matrix, cleared in a discovered family.

| Ring | Marks | Also |
|---|---:|---|
| Near orbit | 3 | |
| Home system | 9 | |
| Neighbouring stars | 18 | two families cleared at Stellar or harder |
| Across the galaxy | 28 | one family cleared at Galactic or harder |
| Deep field | 40 | two families cleared at Galactic or harder |

A charted destination offers one free seeded puzzle at the family's lowest band
(`expedition.discovery.v1.<kind>`, or `c1` with the calibrated recipe). Only solving an
Odyssey puzzle discovers a family: a start, a Daily trial, a League result or a purchase
does not. No entitlement, currency or calendar is an input to the graph.

To add a family: give it a `Destination` at the end of the list, with routes from families
already there, its lowest calibrated band and a free angle on its ring; add its row to the
frozen table in `OdysseyDiscoveryTests` and its boards to `DailyPinTests`. Never edit an
existing destination.

In the app (`ProgressStore.discoveryEnabled`, internal builds): Odyssey opens directly
on the discovery frontier. Its current chapter, count and chart orient the player;
one reachable free discovery is primary, other reachable ones remain selectable,
and the next unmet mastery gate leads directly to Atlas. The graph summary is
read-only and uses the original admission rules. Farther signals are collapsed
under Full frontier; Cosmos journey opens the existing planet map with history,
landing sites and advance, and has a direct return to discoveries. Atlas shows
Resume, Discovered with mastery, Collections and Undiscovered. An undiscovered family can't be started from Atlas, a
collection or a map site (something already started stays playable). Daily may still offer
it as a trial, and League is unaffected. Public builds, the web app and the dormant
canonical host keep every family open.

Required discoveries gate the next scale: a journey map that needs every site in a system
waits until the families there are discovered. All of them are reachable free of charge.
A family already solved on a journey map counts as discovered; one only played in Atlas
doesn't.
