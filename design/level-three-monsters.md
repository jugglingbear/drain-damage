# Level 3 creature proposals

BJ has a whole fleet of evidence and very little patience. Give the exhausted solo hero time to see one odd
detail on the wrecks before the first fight. Match that clue to the chosen culprit. Who started the
sewage trouble can stay open even after we know what happened to the vans.

The [playable street layout](../data/residential.json) places the apartment door 7,260 pixels from the
spawn. Prototype 303 verified the extended street with Plug Ugly. Prototype 304 adds two Joint Vipers and two
Hose Beasts alongside two hydrants and four harmless wall coils. Interior and boss pitches remain separate.

## Outside the houses

### Plug Ugly first playable slice

The current [actor](../scripts/plug_ugly.gd) and [renderer](../scripts/plug_ugly_view.gd) supersede the old
socket and flange sketch. The living cast-iron hydrant walks in from an edge. Once home and clear of the hero,
it wanders or approaches, plants its feet, loosens its rear cap and charges forward. Its direction locks at
the start of the warning. Water goes backward. Shots can hit the body as it walks onto the street, including while it waits for the hero to clear its arrival point.

- The full 54 by 63 body accepts shots. Hero contact uses a foot-aligned 42 by 53 box, forgiving the outer six
  pixels on each side and the top ten. Direct contact deals ordinary damage throughout active play, including recovery. Entry, rear spray, loose caps and remains are harmless. No weak point or armor multiplier applies.
- Every charge locks direction for a full 1.2 seconds with its brace animation visible.
  Losing the warning area at either screen edge cancels the windup. The next attempt starts from zero.
- Provisional timing gives 0.28 seconds of propulsion and 0.45 seconds of recovery
  including a 0.16-second skid. The charge and skid cover at most 151.2 pixels within authored patrol bounds.
- Hits tint the body without interrupting the charge. Lethal damage cancels contact and propulsion immediately.
  The collapse plays once and leaves the final wreck on the sidewalk.
- Plug Ugly starts at 144 HP on every difficulty. Ordinary bars
  follow the optional enemy bar setting. In packaged City play, Tony needs 12 landed pressure shots and Sean needs eight heavy plungers.
- Repeated charges and stationary offensive discharge remain optional. No other attack is in this slice.
- The [registered strips](../assets/bestiary/plug-ugly/manifest.json) draw at 75% of source size, 1.5 times the original
  display size, including the jet and remains. All poses share a foot pivot. The renderer
  attaches the harmless jet at source pixel (96, 76) during propulsion and mirrors it with the body. Native
  isolated review covered both directions and the final wreck. The enlarged version is in the extended street.
- Nonlethal damage triggers the [cast-iron hit](../audio/sources/plug-ugly-hit-v2/manifest.json), including
  walk-in hits. Each hydrant has a 65 ms cooldown. The three-voice limit lets consecutive impacts overlap.
  [Death auditions](../audio/sources/plug-ugly-auditions-v1/manifest.json) await selection before canonical
  profile, gallery, catalog and combat registration. Backstory remains pending.

### Joint Viper and Hose Beast

See the [Joint Viper preview](../bestiary/joint-viper/preview.json) and
[Hose Beast preview](../bestiary/hose-beast/preview.json). Both heroes reached the apartment in packaged
checks. Native review sampled emergence, attacks and collapse. Final difficulty balance remains open.

The [actor](../scripts/residential_monster.gd) and [renderer](../scripts/residential_monster_view.gd) share
the same attack geometry. Both creatures wait for body clearance before contact damage. Each locks
direction during its visible windup. Leaving view cancels the windup. Hits flash
without stunning. Defeat immediately ends danger and leaves harmless remains after a 0.65-second collapse.

- **Joint Viper** starts underground. The pavement cracks for two seconds on every approach. It tracks a spot
  116 pixels behind the hero at 175 pixels per second, then commits for the final 0.35 seconds. Reversing can
  draw it to the other side. Overlapping the site delays danger. The head and joints become targets as they
  emerge. Shots pass over underground travel and the bare flange. Every ambush takes 0.50 seconds to rise
  and 0.50 seconds to brace. The 0.42-second water whip follows even
  if the hero has moved beyond reach. The cycle repeats with remaining HP until defeat or until the Viper clears
  the left edge of the screen. Its exposed head, neck and base
  take equal damage through separate regions that follow each pose. A brief water whip extends from the mouth, holds
  and retracts. The tip stays within
  160 pixels horizontally of the root. An elevated target can draw a diagonal strike. The stream cannot
  be shot. The old moving loop, mouth bonus and detached projectile ideas are superseded.
- **Hose Beast** starts as an ordinary wall coil. Four identical hoses stay inert. The first live coil drops
  ahead of the hero. The second waits until the hero passes its mount by 180 pixels. Once detached, a coil
  follows the hero along connected sidewalk even from offscreen. It needs a full visible 1.2-second burnout
  to charge. Its direction stays locked through the roll and skid. After recovery it can turn for another pass.
  Its 52 by 47 contact area stays dangerous during recovery. Cosmetic leaks
  remain pending. It has no projectile or whip.

Both the iron main and the rubber hose start at 144 HP. Both use
ordinary optional bars. In City, Hose Beast takes the same 12 pressure shots or eight heavy plungers as Plug Ugly.

[Hit and death auditions](../audio/sources/residential-viper-hose-auditions-v1/manifest.json) await selection.
Canonical profiles, gallery, catalog and combat registration remain pending. Backstories are unassigned.

### Residential aerial encounters

[Rattlerang](../bestiary/rattlerang/preview.json) coils on an overhead perch. Its rattle warns of the dive.
The spinning body crosses the playable lane, curves back and threatens the hero again as it returns to the
same perch. The return path needs to read against the sky and house fronts.

Rattlerang starts with 96 HP on every difficulty. Tony needs eight landed pressure shots and Sean needs six heavy plungers.

After each return, Rattlerang rests on the wire, then targets the visible hero
again. Each repeat dive locks the hero’s current position when the full 1.2-second warning begins and follows that
committed path. Touching the viewport edge counts as visible. Losing visibility clears engagement, so the original
first-dive detection rule applies on reentry.

[Rainsnake](../bestiary/rainsnake/preview.json) starts as a recognizable coil around a background branch.
The head lifts and the jaws open. The incoming strike takes about 0.448 seconds to reach a random point on
the screen. A single thud and a thick spiderweb mark that point. The glass stays cracked for ten seconds
of play, then fades over 0.65 seconds. The snake springs back
into the lane before it can hit the hero or take projectile damage. It lands on the sidewalk,
where it pursues across the supported sidewalk. When a hero crosses behind it, the snake travels forward, brakes,
and pauses before turning to chase again. Contact stays dangerous through the turn.
Test how well both heroes can see the branch coil and where the snake enters
their lane. Sean left its apparent size open for playtesting.

### Residential encounters in Prototype 346

Residential has 36 encounter slots. Twelve Plug Uglies, eight Joint Vipers, eight
[Flying Cobras](../bestiary/flying-cobra/preview.json), three Rattlerangs, two Rainsnakes and three Hose Beasts
share the street. A slot can expire if its entrance is unsafe. Three other hose mounts remain inert.

Cobras patrol until they spot the hero within 300 pixels. They can then follow beyond their starting patrol.
A Cobra locks its target within 220 pixels, with 0.9 seconds of warning and a minimum hover of 0.1875 seconds.
Separate Cobras must start their warnings at least 0.65 seconds apart.
All eight stay airborne. The hood flares and the throat swells before three globs leave the mouth
0.26 seconds apart. Each flies straight toward the same locked position at 360 pixels per second.
A sidestep can evade the whole volley. Each glob disappears on contact, leaving the pavement clear.
The Cobra shifts sideways after firing, then turns if needed before aiming again. Shoot up or diagonally.

Two [Downspouts](../bestiary/downspout/preview.json) hang from house gutters. Harmless drips mark the lane
before a heavy stream falls. Cross during the dry interval or get clear before the stream reaches the sidewalk.

### Commercial sector

Add Lawn Enforcement Officers when Commercial work begins. Animated sprinklers beside landscaped storefronts
reduce traction, carrying the hero forward without dealing direct damage.

### Other residential concepts

- **Septic Tank** is a flush, indestructible mortar hazard. Its lid is safe between eruptions.
- **Pop-Up Punk** fires water projectiles from a retracting sprinkler. Underground phases are protected.
- **Hose Bibbler** and Post Haste were dropped. Preserve their original sheets as design history.

### Residential ideas still under discussion

- **Backflow Bandit** opens twin brass wheel valves, inhales and blows the hero backward. Try displacement alone
  with a short pulse and a stationary recovery target. Leave dry ground behind.
  [Concept art](level-three/monster-concepts/backflow-bandit-gameplay-v1.png)
- **Cesspool Sally** overlaps Punk’s emergence and the tank’s lob. Recommend shelving her.
- An optional later Viper variation could break diagonally out of a marked crack before settling into its
  approved upright stance. Keep the first vertical emergence. A foreground attack can wait for a clear use.
  Sean wants familiar attack rhythms mixed with new directions wherever they suit the creature.
- **Turf Thief** rolls a strip of lawn around itself like a carpet, collecting anything
  standing on it. A straight seam peels up first. Jump onto the bare dirt behind it and shoot the soft underside
  as it unrolls. The dirt stays walkable.

## First detour through the apartment

Sean chose the apartment as the mandatory first interior in the [Level 3 route](level-three/route-proposal.json).
The hero crosses the building and returns to the street beyond the first spill. The house pitches below
belong to the earlier route.

Sean rejected the entire [house sheet](level-three/monster-concepts/02-house.png) and
[apartment sheet](level-three/monster-concepts/03-apartment.png). No reason was given.
Other sheets retain their previous status. These six new pitches are for discussion only. Hold replacement art.

### Earlier house proposals

- **Trap Jaw** lives under the kitchen sink. The U-shaped drain unscrews one end and swings down like a jaw.
  A wedding ring rattles around the bend before it bites. Back away and shoot the soft washer inside its mouth.
  On defeat the ring rolls across the tiles.
- **Pop-Up Pete** is a bathtub stopper with a long rubber neck. It seals the drain and inflates under backpressure.
  When the chain pulls taut it pops straight up, then lands wherever the loose end of the chain fell.
  Step off that spot and hit the stretched neck before it plugs itself back in.
- **The Drip** is a tiny leak that builds a body one drop at a time under a basement pipe. Its reflection on the
  floor grows as it hangs overhead. Step aside when the neck thins. Break it in midair or hit the little mineral
  heart skittering back to the pipe after the splash.

### Apartment candidates for the first detour

- **Stack Jack** climbs inside the shared waste stack using cleanout caps as stepping stones. Caps bulge in
  sequence as it climbs. One starts spinning loose before Jack punches through at that height. Pass beneath
  a high punch or jump a low one. Hit the arm while it screws the cap back in.
- **Hammer Time** lives in the building’s hot water return. It slams a valve shut and sends a visible kick
  down a run of loosely mounted pipe. Each bracket jumps in turn. Jump the traveling kick or hit an open
  drain cock ahead of it to bleed off pressure and leave the little hammer head dazed.
- **Cross Connection** nests between two communal hose taps. It swaps their hoses whenever one starts to swell.
  One hose sucks loose floor debris in and the other spits it out. Watch which hose fills, move clear of its
  mouth and shoot the bare belly when both hoses disconnect for the swap.

Earlier discussion paired Trap Jaw and Stack Jack as leads for their respective locations.
Jack needs several homes sharing a drain for the joke to work. Pete and The Drip touch on Tony’s optional
bathtub and drip ideas. Would Sean like either connection developed?

## Side-view detour candidates

Sean questioned how well many concepts would play in a 2D run-and-gun. Sheets 4 and 5 remain alternatives.
These text pitches assume a flat lane, with the enemy ahead and a clear retreat.
Size targets across both heroes’ standing
shot heights, which vary with costume and pose. Make the whole indicated part hittable. No precision aiming, interaction
button, depth movement or firing behind the hero is required. Keep doors quiet and windows clear.
Leave a dry body-width landing and retreat pocket. After backing up, allow time to face forward again.
Keep targets clear of counters. Directional fire remains available. Test short and full jumps with both heroes.

### Laundromat (tentative location preference)

- **Off Balance** is a round washer drum walking on two suspension springs. One wet boot tumbles inside.
  When it sticks at the top, both springs squat. The drum hops one body width toward the hero and lands hard.
  Back up and shoot through the round glass as it wobbles. The drain hose pulls it home before another hop.
  The boot stays inside. Its position lets the player predict the hop even with the sound off.
- **Ringer** has two fat horizontal rollers stacked like lips. A wet towel feeds between them until only the
  knotted end sticks out. It spits the twisted towel left along the floor like a rolling pin. Jump it and shoot
  the exposed gap between the rollers as they chatter. The towel exits harmlessly behind the player.
- **Standpipe Stilt** balances on an inverted U of washer hose. Its two feet are open pipe ends. One foot lifts,
  drips and plants on a visible floor drain ahead. A short vertical geyser erupts there once. Walk past the drain
  before it fires or stop short. Shoot the swollen bend as the creature settles back onto both feet.

Try Ringer alone beside the first solid wall. Let the player land and fire before Off Balance wakes in the
next bay. Save Stilt for a service room with a plainly visible drain. Never put that drain on a required landing.

### Salon (alternate location)

- **Bangs** is a shampoo sprayer with a heavy fringe of wet hair hanging over its eyes. The fringe blows
  straight up as pressure builds. A narrow horizontal rinse fires left above a standing head and catches
  jumpers. The top nozzle lifts above head height while the eyes stay at chest height. Run under the stream
  and shoot the exposed eyes. Keep it against a solid wash-station wall.
- **Rat Tail** is a drain-dwelling braid with a pointed comb snagged in its tip. It draws back like a pool cue,
  dragging the teeth across the floor to mark its reach. The tip thrusts left along that exact strip and sticks.
  Jump the thrust or stay beyond the scrape. Shoot the thick upright knot rooted at the basin waste outlet.
- **Double Dip** is a deep shampoo basin on rocking feet with two porcelain neck rests like horns. It rocks back
  until a pair of dense lather blobs rise above the rim. One tips out close, then the other arcs farther left.
  Both burst on landing. Step into the first splash spot once it clears and shoot the drain in the tilted bowl.
  Show both landing shadows before release and leave the near spot dry through recovery.

Teach Bangs with clear floor underneath. Farther on, let Rat Tail scrape only after the overhead rinse stops.
Try Double Dip alone in a wider wash bay. Its two fixed arcs need room for a safe standing gap.

Ringer and Bangs make the simplest first tests. One rewards jumping and the other rewards running straight
through. Rat Tail strikes directly where Split End moved furniture. Stilt chooses a drain instead of firing
Sputtervalve’s spark. Bangs shares Tony’s faucet theme and Rat Tail recalls his hair ball note. Would
Sean like either idea taken further? All timings, clearances and hit windows still need both heroes tested.

### Earlier laundromat options

After the apartment, the hero reaches a second spill on the commercial street. If the laundromat is selected,
keep that spill visible through its front windows along with the matching street landmarks.
All three creatures stay below the sill or on the back wall beneath a counter.
Keep floor warnings visible throughout. Leave both door thresholds quiet.

- **Short Change** lives in the front machines’ coin returns. A row of little trays rattles toward the hero.
  It races along that row biting at ankle height, then stops to count its quarters. Jump the passing bite
  and shoot while it counts, or hit an open tray ahead of it to spill its fare and stop it early.
- **Crease Beast** lives in the wash/fold counter. Two little hands pinch the ends of a folded sheet.
  It snaps the sheet straight along the counter edge at jump height. Stay on the floor and fire at the hands
  while they fold it back. Keep the entire reach inside the solid counter backdrop.
- **Lint Pilferer** works the rear service vents. It steals loose lint from its own filter and packs it over
  another creature as temporary padding. A thin tuft points toward the intended recipient. Shoot the bundle
  in transit or hit the exposed filter before it reloads. Padding leaves every attack cue visible.

Teach the thief on a rattling empty tray before it can protect Short Change. For a harder repeat, let the sheet
snap finish before the trays start moving. The hero can land safely and see the far side of the spill before
leaving through the rear service exit. Keep all effects off the glass.

### Earlier salon options

- **Split End** braids two chair backs together across the aisle. Loose strands draw taut from opposite ends.
  Shoot the crossing before the chairs clap together or follow one chair inward and hit the knot from behind.
- **Permanent Wave** winds the trailing edge of a rubber floor mat onto a roller. A traveling hump lifts the
  hero toward low hot dryers. Step off the mat or shoot the roller to send the hump back under its owner.
- **Second Opinion** lives in a three-panel mirror. Copies mime the next lunge while the real creature leaves
  a greasy handprint. Move out of the mimed path and hit the marked pane. Cracked copies fall harmlessly.

## Commercial frontage

- **Till Death** grows a row of cash drawers like ribs. Price windows pop up above the drawers about to extend.
  Stand in a blank bay and shoot the exposed receipt roll as it reels the drawers back.
- **Proof Positive** feeds on bakery yeast. Dough rises around incoming shots and hardens into a shell. Pause
  until bubbles burst along the top, then fire through the vent. It sheds the crust forward if left alone.
- **Pallet Jackrabbit** slides its forks under a stack and tips it one crate at a time. Watch which corner lifts.
  Slip behind the leaning stack or shoot the release pedal to settle the load on its feet.
- **Closing Time** eats the bottoms of shop shutters. Falling filings mark each bite. It drops with the last slat,
  leaving the doorway permanently clear. Back up and shoot its exposed belly as it chews its way back upward.

## Who wrecked the vans?

### The Main Event (Sean’s provisional choice)

BJ points out a round hole punched clean through a van. The torn roof metal curls outward. In the service yard
the pavement heaves and the whole municipal junction rises like a serpent. Several of BJ’s wrecks come up with
it, skewered from underneath on branching mains. Leave the cause of the wider outbreak open.

One buried trunk anchors the creature. Offset elbows carry its weight as successive sections rise and turn.
A broad distribution manifold forms the head. A single oversized working meter gives the player a face to
follow. Hydrants grow from the shoulders as pressure outlets. Valve wheels turn at branch roots to divert flow.
Keep the head readable even after the last wreck comes off.

- A sweep starts with the elbows winding to one side. Ground movement travels out from the planted trunk.
- For pressure, the needle climbs and the selected outlet rattles. Give the player both cues without relying on color.
- Each throwable wreck sits on a plain upward spur with room to slide off its open end. The branch tips back
  and the chassis slips toward the tip before release. Spend each wreck once. Keep it clear of floor warnings.
- When flow changes branches, protective collars draw apart around flexible joints. Show the same exposed
  material at every opening. Keep a target within ordinary solo fire range and clear of the falling wrecks.

Joint Viper strikes with a single anchored neck. The Main Event reroutes pressure through independent branches.
Read its valves to anticipate which part will move next. The last truck stays beyond every attack.
Level Design owns phase order, combinations and yard geometry. These anatomy suggestions remain open to Art.

### Earlier alternatives

The following four independent explanations remain available if the yard direction changes.

#### 1. The Impounder

Every wreck has two neat dents under the rear doors. BJ points out that somebody even lined them up.
A territorial tow beast has been stacking the fleet to fence in its nest. It backs toward the last truck.

Twin lift pads scrape along the ground before they scoop. Jump clear and hit the exposed lift joint. Once the
lift jams high, the beast pays out a tow line and drags a wreck sideways. Watch the slack disappear, get onto
the dry loading step and hit the exposed drum. The line goes slack and the last truck stays on its wheels.
The neat parking joke pays off even if the commercial call never comes.

#### 2. The Deductible

All the glass is intact. Every rubber seal, tire and hose is gone. A colony shares one enormous appetite and
travels as a single rolling ring. It has already sampled the spare on the last truck.

The ring stretches oval before bouncing. Walk under the long bounce and shoot the seam on landing. It splits
into two half rings that try to close around the hero. Escape through the wider gap and hit the pale joining
faces before they meet. The surviving truck can leave on its four good tires. BJ gets to count the missing parts.

#### 3. Bay Mother

Each roof has the same broad crease, even on vans parked outdoors. A nesting creature inside the automatic wash
has been hauling vans through sideways to flatten bedding. A strip of familiar upholstery trails from the bay.

Brushes part before a grabbing arm reaches along the floor. Bait it into gripping a loose bumper and shoot its
stretched elbow. With the arm withdrawn, the overhead press tracks the hero until its shadow stops. Step out
and fire into the nest through the lowered frame. The press sticks down. Choose this if a wash fits near the shop.

#### 4. The Surveyor

The vans sit nose down in separate holes. Little survey flags stick out of every hood. A burrowing land thief
has been testing parking spaces for a new basement. A fresh flag lands beside the last truck.

Flags tilt toward the next strip of ground it will undermine. Move to solid concrete and shoot the measuring
tongue when it checks depth. It then pushes the excavated slabs up in sequence. Follow the descending slabs
to reach its exposed crown. Keep a permanent concrete refuge. This option needs the most terrain work.

Any ending can leave BJ with one usable truck and an incoming commercial enquiry. Keep the caller and the
source of the outbreak undecided. The truck needs no escort meter.

## Originality and open choices

Checked against the [bestiary](../bestiary/bestiary.html) and [earlier pitches](../bestiary/monster-ideas.json).
Plug Ugly moves by recoil where Sputtervalve fires from a fixed base. Joint Viper strikes from a buried anchor and
has no venom or rattlesnake boss role. Split End moves furniture without web slowdown. The Deductible stays
in readable connected arcs instead of scattering like roaches or flies. Bay Mother uses a tracking press and
a baitable grip. None requires a returning creature, costume swap or prior boss attack sequence.

[Tony's optional notes](tony-idea-bank.json) include “Faucet monsters”, “Bathtub monsters” and
“Annoyed tenants”.
His snake boss remains separate. No bank entry or roster choice is assumed approved.

Level Design owns placement and roadmap decisions. Art owns appearance, Mechanics owns tuning and Engineering
owns integration. This proposal changes no canonical entries or playable content.

## Encounter handoff

Sean welcomes overlapping threats and difficult combinations. Individual warnings matter even when several
monsters attack together. An isolated introduction for each species is optional.

- In the salon, show the handprint during chair recovery or let the returning mat hump interrupt the braid.
- On the approach, let a drawer catch a shed crust, or let the last shutter drop behind the tipping crates.

Reserve the yard for the culprit alone. The Main Event needs clear overhead space.
The alternate Impounder fits a flat yard with one raised refuge.

## Rejected sheets retained for reference

### Sheet 2

- **Bellows Baby** lives under a loose stair tread. Each footfall pumps it bigger and lifts the next tread.
  When the boards bow, step off to let it wheeze down or shoot the exposed folds. A level hall floor catches falls.
- **Place Setting** walks on dinner forks. It plants them one by one around the spot where the hero stood, then
  snaps a fitted lid over dinner. Leave through the missing place before the last fork lands. Shoot under the lid
  when it lifts to check its catch.
- **Draft Dodger** stretches under a door and sucks loose shoes toward the gap. Watch the laces straighten.
  Stand beyond the shoe pile or jump the rush. A boot wedged in its mouth holds the door open for a clear shot.

### Sheet 3

- **Rent Control** occupies a bank of buzzers. Plates light in the order that spring-loaded doors will swing
  across the hall. Move into a dark recess or shoot a lit button to cancel that door and expose the tenant inside,
  a little brass parasite. Leave the actual route doors distinct.
- **Sock Exchange** turns paired laundry chutes into a single long gut. It catches shots in one mouth and coughs
  them back from the other after its cheeks swell. Hold fire, step clear and hit the empty mouth during the cough.
- **Landing Lord** hangs between floors on a counterweight. Its weight rises in plain sight as it sinks to block
  the lower passage. Take the upper opening or hit the rising weight to leave the creature dangling between both.
