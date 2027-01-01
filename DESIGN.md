# Masterhood 1.2 | Space and time

## Why walking still felt like selecting a menu
The 11×11 view revealed every destination immediately. One swipe always bought one cell. More cells alone would make the same interaction more laborious. The replacement needs to change what players can see, what they can choose, and how they steer.

### Link’s Awakening: continuity and scale
[Aonuma on scrolling and movement](https://www.zeldadungeon.net/aonuma-explains-changes-made-to-links-awakenings-controls-and-overworld-for-the-remake/) separates two decisions: the remake removed screen boundaries to convey geographic continuity, but retained eight directions for its encounter geometry. Masterhood needs the former, not the latter. Continuous displacement, a thumb dead zone and separate wall sliding on each axis let players round a bend without lifting their thumb. A stationary camera near the boundary tells you the area ends there.

[Haruhana’s art direction notes](https://zelda.nintendo.com/links-awakening/blog/director-yoshiki-haruhana/) describe miniature scale and restraint. The hero is the ruler. Towers and trees should be taller than a hero, shadows should share a light source and a cliff should have a top and a face. Saturated moving landmarks should win against quieter ground textures. A shadow at the feet must stay put while a walking sprite rises and falls. The aim here is illustrated 2D depth, not a 3D remake.

### Pokémon: the return trip is a different decision
[Route 22](https://bulbapedia.bulbagarden.net/wiki/Kanto_Route_22) uses terrain, encounters, a checkpoint and a different return path to make a small area memorable. The lesson is not random interruptions. Let players see a threat and decide whether to engage. A safe long route, a contested crossing and a shortcut back to camp give distance a purpose. Masterhood separates optional duels from domain checks: you can find a fight without winning a dice roll. Camps anchor the south, gates lead north. A paired travel stone pays off a detour. Use different waterways and landmarks in each region, not the same corridors recolored.

### Wildfrost: timing becomes visible on the board
[Counter rules](https://wildfrostwiki.com/Counter), [companions](https://wildfrostwiki.com/Companions) and [battle guide](https://wildfrostwiki.com/Getting_Started) distinguish persistent bodies from disposable actions. A counter of one is a question: which unit will take that hit, can I interrupt it, or can I finish the attacker? A charged redraw changes the price of fishing for an answer. If every skill is always available and one shared HP bar takes every hit, neither positioning nor deck construction matters.

Masterhood’s answer is three parallel fronts, one per hero, with a shared hand drawn from the party’s equipment. An ally can cover another front by swapping before committing. Each foe announces its target. When a front clears, its attacker supports another. A hero’s equipment determines the pool and scales with its owner’s domains. A player can spend a beat cycling, delay a foe, shield an ally or combine focus fire with a hero about to trigger. Resolve the card first, then enemies, then surviving heroes. A defeated unit must never attack. This is a party expedition, not a leader permadeath run. Keep the domain rewards and return to the same terrain.

## Device acceptance tests
- Walk a shallow diagonal, release, then slide along a riverbank. No snapping, stuck input after pause or faster diagonals. Follow the river to both crossings. Return through a stone.
- From a saved 1.1 run, visit the party screen. Change one equipped card; see the deck change. Start a voluntary fight, inspect the incoming attack, swap defenders, then play an interrupt. Counters must not advance during inspection.
- Save during battle. Restore the same hand, order, HP and counters. Win, collect a reward, and open the map without losing the exit. Test at small phone width. These are device checks, not claims of completion.
