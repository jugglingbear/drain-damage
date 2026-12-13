# Attack and hazard mechanics reference

Inventory reviewed December 7, 2026 against Prototype 289; proposals updated December 8, 2026.

This reference catalogs enemy behavior and environmental hazards in Drain Damage, and keeps possible additions
separate from implemented mechanics. It supplies a shared vocabulary for designing encounters and expanding the
Bestiary. It does not authorize new mechanics or change game balance.

“Implemented” means present in the current runtime or an existing playable encounter module. It does not mean that
all placements, difficulties, or combinations have received final balance approval. A showcase module is not a claim
that the obstacle appears throughout the main campaign.

## How to describe a monster

A monster is a combination of behaviors, not a single attack label. Give each behavior a stable identifier and allow
multiple behaviors per category. A Gratecrawler can emerge, patrol, stop to wind up, and throw an aimed arc.

| Category | What it describes | Example choices |
| --- | --- | --- |
| Entrance | How it becomes visible and enters play | Walk in, emerge, descend, assemble, surface |
| Movement | How it travels between attacks | Stationary, patrol, wander, pursue, fly, ceiling crawl |
| Attack | What threatens the hero | Charge, bite, projectile, grab, sweep, falling strike |
| Targeting | How it chooses direction or destination | Fixed lane, position lock, lead aim, continuous tracking |
| Warning | What tells the player an attack is coming | Pose, sound, floor marker, flashing opening |
| Active phase | When contact or an attack can hurt | After emergence, during sweep, after projectile impact |
| Recovery | What happens after attacking | Pause, land, withdraw, reload, expose weak point |
| Defense | How incoming player attacks are resisted | Armor, closed mouth, hidden phase |
| Vulnerability | When and where damage is accepted | Open mouth, exposed body, designated weak point |
| Reaction | Response to a hit or changing conditions | Flinch, recoil, interrupt, enrage, retreat |
| Death and aftermath | What remains or changes | Corpse, collapse, transformation, opened exit |
| Encounter rules | When and how it participates | Trigger, wave, pursuit range, reset, concurrent limits |
| Stats and difficulty | Numbers and mode-specific behavior | HP, damage, speed, timing, counts, pattern selection |

Movement and targeting are independent. A stationary monster can aim at the hero; a wandering monster can fire at
fixed locations. “Random” should identify what varies: path, timing, count, species, lane, or attack selection.

For implementation and review, follow the shared
[monster behavior contracts and acceptance rules](agent-task-requirements.md#monster-behavior-contracts-and-acceptance).
They distinguish admission, patrol, attack travel and pursuit limits; require readable direction changes and
art-aligned shot/contact regions; and define real-gameplay counter tests for both heroes. The linked Level 1
Flushfiend example is a species-specific precedent, not a universal timing prescription.

### Contact damage default

Design default: touching a living, active monster damages the hero. Record each exception explicitly.

Current behavior is state-dependent rather than unconditional sprite overlap:

- Some entrants are harmless until they become safely visible and their activation warning finishes.
- Hidden, assembling, dead, or otherwise inactive phases are not automatically damaging bodies.
- Ordinary hits respect the hero's temporary damage immunity. Pit falls and boss capture use separate rules.
- Skitterling rat contact uses the visible insect body in eligible phases, with an emergence gate on pipe exits.
- AYCE's actual visible head can capture the suited hero, including while airborne and during temporary hit immunity.
  Developer invincibility is a separate exception. This is a capture/death mechanic, not a normal one-HP touch hit.
- AYCE's Shark nose is a separate ordinary hazard; it is harmless during recovery.
- Environmental fly swarms can hurt other monsters as well as the hero, with their own contact cooldown.

A future Bestiary should show **contact behavior** and **contact exceptions** separately from projectile damage.

## Implemented entrances and movement

| Mechanic | Current example | Behavior |
| --- | --- | --- |
| Offscreen walking entrance | Flushfiend | Enters from a side rather than visibly appearing in place |
| Floor emergence | Gratecrawler | Appears through a floor opening before engaging |
| Perched or ceiling placement | Sputtervalve | Holds a fixed firing position; mounting variants exist |
| Aerial entrance and pursuit | Hallowed Widow | Flies into an encounter and engages the hero |
| Ceiling crawl | Cuddlebug | Moves along ceiling before web attacks |
| Swarm assembly and transformation | Skitterling | Roaches assemble into rat and alligator forms |
| Pipe concealment and exit | Skitterling rat | Withdraws into a pipe, warns, then launches back out |
| Water dive and resurfacing | Skitterling alligator | Moves between floor combat and water behavior |
| Ground patrol and pursuit | Flushfiend | Patrols, detects the hero, follows, brakes and turns |
| Ground patrol with firing stops | Gratecrawler | Walks its patrol and pauses for muck throws |
| Aerial dive and return | Hallowed Widow | Commits to a swoop, rises, pauses, then repeats |
| Wander and burst pursuit | Gnatastrophe | Wandering flight with faster hunting charges |
| Rooted boss | Clogfather | Holds its arena position while emitting attacks and pressure |
| Front, rear, overhead and water approaches | AYCE | Changes position and presentation by attack |

Sources: [ordinary enemy runtime](../scripts/opening_trial_game.gd),
[fly swarm runtime](../scripts/sewer_swarm.gd), [ceiling spider runtime](../scripts/devil_spider_runtime.gd),
[Skitterling encounter](../scripts/skitterling_encounter.gd), and [AYCE encounter](../scripts/ride_ayce.gd).

## Implemented attacks and control effects

### Ordinary monsters

| Mechanic | Current example | Threat and response |
| --- | --- | --- |
| Contact pursuit | Flushfiend | Chases into the hero; create separation or shoot |
| Committed aerial swoop | Hallowed Widow | Warns and dives toward a committed target; move clear |
| Stationary projectile volley | Sputtervalve | Charges and fires purple bolts from its mount |
| Aimed ballistic throw | Gratecrawler | Throws muck toward the hero's locked position |
| Swarm contact and hunting charge | Gnatastrophe | Moving cluster threatens contact; avoid or destroy |
| Web projectile and capture | Cuddlebug | A hit cocoons the hero and starts hauling them upward |
| Button-input escape | Cuddlebug | Repeated distinct escape inputs tear the cocoon or floor snare |
| Persistent floor snare | Cuddlebug | Missed web creates a temporary trap; escape independently of hauling |

Gratecrawler chooses the target at windup, releases from its animated hand, and can use a higher arc when scenery
blocks the ordinary trajectory. It suppresses impossible throws. This is **position-locked ballistic aim**, not homing.
Cuddlebug's current escape counts are six inputs for a cocoon and three for a floor snare; these are tuning values.

Sources: [Gratecrawler profile](../bestiary/gratecrawler/monster.json),
[Sputtervalve profile](../bestiary/sputtervalve/monster.json),
[Hallowed Widow profile](../bestiary/the-hallowed-widow/monster.json),
[Gnatastrophe profile](../bestiary/sewer-flies/monster.json), and
[Cuddlebug profile](../bestiary/devil-spider/monster.json).

### Skitterling mini-boss

| Form | Mechanic | Threat and response |
| --- | --- | --- |
| Rat | Wall climb and pounce | Climbs, warns, then leaps toward a committed landing area |
| Rat | Ground rush | Warns, then rapidly closes distance along the floor |
| Rat | Pipe ambush | Retreats, gives an exit warning, launches, then recovers |
| Rat | Body contact | Visible active rat body damages on contact |
| Alligator | Tail sweep | Warned close-range sweep; clear the affected floor area |
| Alligator | Jaw attack | Close-range jaw threat with a recovery phase |
| Alligator | Ground charge and turn | Charges across the floor, with a distinct turn phase |
| Alligator | Water transition | Dives, swims, warns and resurfaces into the attack sequence |
| Alligator | Mixed ballistic debris volley | Six throws mix a hero-position target with randomized floor targets |

Transformations are encounter phases, not separate monster entrances every time. Vulnerability and contact must
be specified per phase. A projectile aimed at where the hero stood can miss after the hero moves.

Source: [Skitterling encounter state machine](../scripts/skitterling_encounter.gd).

### Clogfather boss

| Mechanic | Behavior | Player response |
| --- | --- | --- |
| Aimed sludge bursts | Re-aims each launch; shots then travel on their fired trajectory | Dodge between shots |
| Overhead acid rain | Warned falling columns become temporary floor puddles | Leave marked areas |
| Destructible moving gas | Gas moves within bounds and can be shot apart | Clear or avoid patches |
| Reinforcement pressure | Adds other enemy threats during boss patterns | Manage overlapping threats |
| Alternating weak points | Low/high mouth openings require different firing positions | Use grounded or jump shots |
| Phase escalation | Remaining health changes pressure and attack combinations | Adapt to denser patterns |

Gas is destructible but does **not** home toward the hero. Sludge aiming at each launch is also not homing.
The armored boss and its accepted weak-point windows are separate from the emitted hazards.

Sources: [Clogfather encounter](../scripts/clogfather_encounter.gd) and
[room damage integration](../scripts/clogfather_room.gd).

### AYCE boss

| Attack | Mechanics | Main response |
| --- | --- | --- |
| Rear-End Buffet | Four rear chomps progressively remove the track behind the hero | Move forward |
| Head-on Hunger | Forward lunge breaks a full-width track opening | Time the rocket jump |
| Sushi Buffet | Two- or three-piece volleys vary side, split and full coverage | Bank dodge or jump |
| Shark Attack | Moving nose hazard threatens collisions across the channel | Steer clear |
| Taste Your Fear | Overhead Flush-object barrage alternates heavy and light objects | Read markers, steer or jump |
| Industrial Inhalation | Pulls the hero toward its mouth; debris accelerates across banks | Resist, dodge or jump |
| Tongue Tripwire | Low and high tongue threats occupy different banks | Choose the bank and jump appropriately |

Additional AYCE rules:

- **Terrain destruction:** heavy barrage objects create holes; light objects remain ordinary drifting contact hazards.
- **Attack telegraphs:** incoming barrage markers are harmless before impact. Sushi has a harmless initial launch blend.
- **Suction:** backward movement overcomes the pull; debris becomes harmless during final ingestion.
- **Capture:** the actual projected head can swallow the hero. Capture is checked before pits and ordinary hits.
- **Mouth-only damage:** a charged BFP ray must enter the visible mouth. Face, nose and forehead hits do not count.
- **Discrete successful shots:** one successful hit per charged discharge; current victory target is twelve hits.
- **Visible admission:** actual jaw presentation governs mouth admission, including transitions; an old list of only
  three scheduled vulnerability windows is not the current rule.
- **Defeat:** the final hit starts The Last Supper sequence before the ordinary victory flow.

Taste Your Fear is now the overhead object barrage. Its earlier puncturing-tongue description is obsolete.

Sources: [AYCE profile](../bestiary/ayce/monster.json), [attack and hazard model](../scripts/ride_ayce.gd),
[barrage model](../scripts/ayce_barrage.gd), [mouth geometry](../scripts/ayce_mouth.gd), and
[host collision ordering](../scripts/level_two_ride.gd).

## Implemented environmental hazards and traversal pressure

| Mechanic | Current use | Required response |
| --- | --- | --- |
| Unsupported gap or pit | Side-scrolling routes and the ride | Jump or use supported terrain |
| Falling object field | Level 2 Flush | Read falling objects and move through safe space |
| Current and drain pull | Level 2 Flush | Steer against flow; avoid premature drain contact |
| Solid lane blocker | Valve stems and baffles | Change bank; do not assume jumping clears a tall solid |
| Low barrier | Channel flange and buckled grate | Jump over it |
| Overhead obstacle | Hanging plug and brush curtain | Steer around; jumping can make contact worse |
| Sweeping obstacle | Float-arm showcase module | Use the clear bank around the sweep |
| Broken channel | Elbow breach and authored openings | Choose supported banks or jump |
| Small landing islands | Cleanout caps and broken porcelain basins | Chain jumps and bank changes |
| Automatic ramp launch | Emergency flume and later ramp sections | Align before takeoff and steer toward support |
| Different-bank landing | Wave 3 ramp | Change bank while airborne; other landing banks are holes |
| Descending track-breaker | Maintenance hand module | Read impact, then jump the resulting opening |
| Falling strainer | Ride machinery sections | Avoid the impact and the hole it leaves |
| Long partial-width opening | Ride strainer patterns | Use the remaining supported bank |
| Short full-width opening | Ride strainer patterns | Jump; no bank-only bypass |
| Compound gate | Middle-lane gates with low obstacles | Combine lane alignment with jumping |
| Boss-created opening | AYCE bites and heavy barrage | React to newly destroyed track |
| Lingering damage area | Acid puddles and moving gas | Avoid the area or destroy eligible hazards |
| Movement restraint | Floor web | Escape the snare while other enemies continue acting |

On the ride, a pit fall uses actual supported footprint and the existing **65% overlap** rule, not merely whether
an image overlaps a hole. Jump height and landing support matter. A long partial-width opening and a short full-width
opening create different decisions; obstacle length alone does not establish whether a jump is possible.

Warnings, retreating obstacles, harmless fly-ins, scenic water, and cinematics should not be labeled damaging hazards
unless their active collision rules actually allow damage. Dispensers/checkpoints are friendly health restoration,
even when their presentation includes replacing the hero.

Sources: [Flush simulation](../scripts/level_two_flush.gd), [Flush debris](../scripts/flush_debris.gd),
[ride showcase definitions](../levels/level-two-ride-showcase.json),
[continuous course](../scripts/ride_continuous_course.gd), [Wave 3](../scripts/ride_wave_three.gd), and
[ride support model](../scripts/ride_showcase_model.gd).

## Proposed mechanics and variations

These entries are possibilities unless explicitly marked as future direction. No listed proposal is implemented merely
by appearing here. Existing related behavior is noted to distinguish proposals from finished features.

| Proposal | Status and distinction |
| --- | --- |
| Slow forward walker | Existing pursuit supplies a base; a strictly one-direction slow walker is a possible variant |
| Random wanderer that throws | Patrol throwing exists; independent random roaming plus throwing is a proposed variant |
| Immobile lobber targeting hero position | Combines stationary shooting and ballistic targeting in a new role |
| Pop-up projectile ambusher | Floor emergence exists; repeated hide, emerge, fire and retreat can be a separate cycle |
| Short and long charge variants | Charges exist; define distance, speed, warning and recovery per variant |
| Frontal shot absorption | Proposed directional defense: frontal hits are consumed without damaging the enemy |
| Frontal projectile reflection | Proposed directional defense: frontal projectiles are redirected back into play |
| Permanently invulnerable enemy | Sean wants at least one eventually; creature, placement and timing remain undecided |
| Indestructible timed overhead crusher | Proposed combination: a smash immune to damage that must be timed or dodged |
| Smash from above | Existing hand/strainer impacts provide examples; new monster-specific smashes remain proposals |
| Smash from the background | Proposed depth attack; mark its impact footprint before it enters the playable plane |
| Smash from the foreground | Proposed depth attack; preserve visibility of the hero and escape route |
| Destructible homing projectile | Proposed; unlike existing launch-targeted shots, it would steer after firing |
| Predictive projectile aim | Proposed lead targeting; aims where the moving hero is expected to arrive |
| Web slowdown instead of immobilization | Optional alternative to the implemented floor snare |
| Rising valve walls | Deferred moving-hazard idea; ordinary valve blockers already exist |
| Roots as spikes | Optional Tony idea-bank hazard |
| Steam leaks | Optional Tony idea-bank hazard |
| Dripping hazards | Optional Tony idea-bank hazard; acid rain is already a specific implemented attack |
| Electrical hazards | Optional Tony idea-bank hazard; timing and water interaction remain undecided |
| Shadow versions of the heroes | Optional rival-enemy idea; attack copying and encounter behavior are unspecified |
| Ambient critter kills provoke boss | Optional idea; atmospheric reaction versus combat consequence is undecided |

### Frontal absorption and projectile reflection

These are two distinct proposed defenses, added by Sean on December 8. Neither implies that the entire enemy is
invulnerable; side or rear vulnerability remains a separate design choice.

- **Frontal shot absorption:** the front-facing defense consumes incoming shots without taking damage. It does not
  return a projectile. “Absorption” does not imply healing, stored energy, or a powered counterattack unless specified.
- **Frontal projectile reflection:** the front-facing defense redirects an incoming projectile instead of consuming it.
  The reflected projectile can become a threat to the hero if that ownership/damage rule is selected.

Define the protected angle relative to the enemy's facing, how the defense behaves while turning or attacking,
and whether the sides and back remain vulnerable. Give absorption and reflection visibly different feedback.
Possible counterplay includes flanking, waiting for an exposed phase, or using a weapon that bypasses the defense;
none of those exceptions is selected yet.

For reflection, choose whether shots return along their incoming path, bounce by impact angle, or aim toward the
shooter. Specify reflected speed, damage, ownership, friendly fire, lifetime, and a reflection limit to prevent endless
bouncing. Also decide which projectile types qualify. Continuous beams, water jets, explosions, melee, and specials
need explicit rules rather than automatically inheriting projectile reflection or absorption.

### Invulnerable enemies and timed hazards

**Permanently invulnerable enemy** means the hero cannot damage or kill it with any weapon, including specials.
It is a defense property that can combine with patrol, pursuit, charging, or overhead smashing. This differs from
armor with a weak point, temporary damage immunity, and a boss that becomes vulnerable during certain phases.
Sean's future direction is to include at least one; no species or encounter is selected yet.

**Indestructible timed overhead crusher** is a useful name for the environmental version: a heavy object or creature
warns, slams down, holds briefly, then retracts or resets. The player reads the cycle and crosses during a safe window.
For a creature, use **invulnerable overhead slammer**. Both combine an overhead attack with damage immunity; they
need not share an appearance. A repeating cycle, proximity trigger, or hero-position lock are separate timing options.

The existing smash-from-above entry and maintenance-hand/strainer examples cover related descending impacts.
They do not establish a dedicated repeating invulnerable crusher enemy. Record this combination as proposed.

Before implementation, specify the warning, impact footprint, dangerous phases, hold/retraction timing, and safe route.
Also decide whether contact costs health or causes immediate death, whether the body blocks movement, and whether
it can be interrupted or displaced despite being immune to damage. Give shots clear no-damage feedback. Avoid
required kill gates for an unkillable enemy, and keep checkpoint resets from dropping the hero into an active impact.

For a destructible homing projectile, decide turn rate, speed, tracking duration, health, lifetime, warning, maximum
simultaneous count, and what happens when destroyed. Avoid unlimited perfect tracking with no reliable counterplay.
For a depth smash, distinguish a visual entrance from the moment the attack becomes dangerous on the play surface.

Species concepts such as camel crickets, faucet monsters, bathtub monsters, a snake boss, or a garbage-disposal boss
are creature ideas, not completed attack designs. Keep them linked to the idea bank until their behavior is specified.

Sources: Sean's December 7 mechanics request and December 8 invulnerable-enemy/timed-hazard additions;
[Tony's optional idea bank](../design/tony-idea-bank.json), [project idea index](../design-ideas.json), and
[Bestiary creature ideas](../bestiary/monster-ideas.json). These optional ideas remain unapproved additions.

## Bestiary expansion

The repository already has a [Bestiary gallery](../bestiary/bestiary.html) and per-creature `monster.json` profiles.
Expand these existing records rather than creating a competing monster catalog.

Each future gameplay entry should show:

1. Name, portrait, game sprite, creature role, and where it appears.
2. Implemented, prototype/showcase, proposed, or retired status.
3. Entrance and movement behaviors, including patrol bounds and pursuit rules.
4. Named attacks with targeting, warning, active period, recovery, range, and counterplay.
5. HP, per-hit damage, contact damage, projectile health when applicable, and difficulty overrides.
6. Defenses, weak points, damage immunity, stagger/interrupt rules, and status-effect interactions.
7. Capture/snare behavior and escape rules, separately from ordinary damage.
8. Death behavior, leftover hazards, transformations, rewards, and route changes.
9. Spawn limits, combinations, checkpoint reset behavior, and offscreen rules.
10. Links to canonical balance data, runtime implementation, and relevant verification evidence.

Use reusable mechanic IDs such as `movement.patrol`, `targeting.position_lock`, `attack.ballistic_volley`,
`effect.snare`, and `defense.weak_point`. These are proposed documentation identifiers, not existing runtime APIs.
An attack can combine several IDs; it should still have a readable name and plain-language description.

Do not copy old HP or timing numbers into a new manual without resolving the active encounter profile and difficulty.
The generated [combat bundle](../data/combat.json), creature profiles, and encounter overrides serve different roles.
Label design targets separately from runtime values. In particular, AYCE's twelve successful charged hits are a
special damage contract, not directly comparable to an ordinary enemy's numeric HP.

## Maintenance

Update this reference when a behavior is introduced, replaced, or retired. Keep proposed items separate until gameplay
exists. Review contact exceptions and counterplay when adding combinations. Update the existing Bestiary profiles and
gallery with the corresponding creature changes; keep artwork readiness separate from playable integration.

This reference is a source-based inventory. No new gameplay, artwork, balancing, or full-game playtest is part of this
December 7 documentation delivery.
