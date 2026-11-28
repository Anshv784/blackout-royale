# Gameplay

A night lasts **5 minutes**, after a 3-second countdown. Up to 8 players drop into a dark map. The last one alive wins (or the last team, in duos).

![A night in progress](assets/storm.jpg)

## Seeing and being seen

Everything below is worked out inside the TEE, every tick, separately for each player. Your browser only ever receives what your character can see or hear.

| You see someone when... | Range |
|---|---|
| they are in your flashlight cone (about 38° each side) | 10 tiles |
| they are right next to you, in any direction | about 2 tiles |
| they fire a loud gun (muzzle flash) and you have a line of sight | 16 tiles |
| they stand under a street lamp and you have a line of sight | 16 tiles |

Walls block sight. Smoke blocks sight. Lying prone halves the range you can be seen from.

**What you hear** (shown as pings, with a direction but no exact position):

| Sound | Heard within |
|---|---|
| footsteps (running) | 8 tiles |
| gunshots | 26 tiles |
| reloading | 6 tiles |
| picking up loot | 9 tiles |

Sneaking (`C`) and crawling (`Ctrl`) are silent. The crossbow makes no bang and no muzzle flash.

## Night events

- **The blackout.** Halfway through the night, every flashlight dies for 10 seconds.
- **Two supply drops** land during the night. Everyone hears where they came down until someone opens them.
- **The kill leader** (the living player with the most kills, at least 2) has their direction pinged to everyone else every 5 seconds.
- **Killing someone heals you** by 25.
- **The zone** shrinks in stages. Outside it you take damage until you die.
- **Idle rooms end themselves.** If no living human sends any input for 10 seconds, the night ends.

## The announcer

A narrator voice (made with ElevenLabs) calls out the night's big moments: first blood, final three, last two, the blackout, supply drops, the zone moving, the final circle, the kill leader, going down and getting back up, and the win. It follows the master volume and mute.

## Night modifiers

The VRF seed picks one for each night. Nobody can choose it.

| Modifier | What changes |
|---|---|
| Fog Night | Flashlight and lamp sight drop to 70% of their usual range |
| Hunter's Moon | The kill leader is marked from their first kill |
| Sniper Night | SMGs, shotguns, rifles and LMGs in the loot all become bolt snipers |
| No Lamps | The street lamps stay off |
| Gadget Night | Guns in the loot become gadgets instead |
| One Light | One flashlight in the whole map. Everyone else hunts by sound, the light gives its carrier away, and it passes to whoever kills them |

## Weapons

Everyone starts with a pistol. Everything else is loot: guns, medkits, armour, flares and gadgets. A dead player drops their guns, armour and gadget.

| Gun | Type |
|---|---|
| Vesper | Pistol |
| Hornet | SMG |
| Maul | Shotgun |
| Kestrel | Assault rifle |
| Lance | Marksman rifle |
| Talon | Bolt-action sniper |
| Bulwark | Light machine gun |
| Whisper | Crossbow (silent) |

You can carry two guns and swap between them. The stats bars for every gun are on the Gunsmith screen.

![Gunsmith](assets/gunsmith.jpg)

## Gadgets

You carry one gadget at a time. Hold `G` to aim the throw and release to throw it.

| Gadget | Effect |
|---|---|
| Frag | Explodes, 70 damage within 3 tiles |
| Smoke | A cloud that blocks sight for 9 seconds |
| Flashbang | Blinds everyone nearby for 3 seconds |
| Decoy | Makes fake gunshot sounds for 6 seconds |
| Sensor | Reveals anyone who walks near it, for 2 minutes |
| Night vision | See in the dark for 15 seconds, but the glow makes you easy to spot |

## Rooms and modes

| Room type | Who can join | Bots |
|---|---|---|
| Public | anyone, from the open rooms list | fill empty seats |
| Private | anyone with the room code | fill empty seats |
| Staked | anyone who buys a ticket | none, humans only |

The host picks the map, the number of seats (2 to 8), the bot difficulty (easy, medium, hard) and the mode (solo or duos). In duos, a downed teammate can be revived.

Lobbies can't be held forever. A public lobby can be started by anyone after 5 minutes. A private lobby can be cleared by anyone after 10 minutes, which frees the room.

![Your room](assets/lobby.jpg)

## Controls

| Move | | Fight | |
|---|---|---|---|
| `W` `A` `S` `D` | move | `LMB` / `F` | fire |
| Mouse / arrows | look | `RMB` / `Z` | aim, scope |
| `Shift` | run | `R` | reload |
| `Space` | jump | Wheel / `X` / `1` `2` | swap gun |
| `C` | sneak | `G` | throw a gadget |
| `Ctrl` | prone | `B` | emote wheel |

| View | |
|---|---|
| `Tab` | map |
| `V` | change camera |
| `Q` `E` | turn the camera |
| `M` | mute |
| `Esc` | settings |
| `H` | controls card |

Phones get touch buttons instead.

## Lights on

When the night ends, the World and the full recording become public. The results screen shows the placings, and you can:

- watch the replay with the lights on, at 1×, 2× or 4×
- follow any player
- make a short clip to share
- verify the night: the client replays the recording against the same rules and checks that it matches

![Results](assets/verdict.jpg)

## Operators

Six operators, each with seven outfit colours, plus a finish and a skin for every gun. Everyone at your table sees your choices. They're saved on your device.

![Operators](assets/operator.jpg)
