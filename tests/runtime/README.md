# Runtime regressions

Run `npm run test:runtime` after installing the pinned tools with Rokit. These
tests use Lune 0.11.1 and execute the authored Luau modules as they ship, with
fixtures supplied for Roblox services, avatar loading, networking, and
scheduling.

The suites are themselves checked: `npm test` formats, lints and type-checks
them in strict mode (`npm run check:types:tests`), with Lune's definitions
installed by `lune setup`. `Support.luau` is the harness:

- `Support.load` runs a module with the dependencies and services a suite hands
  it. What comes back has no static type; give it the module's own with
  `:: typeof(require("@Server/..."))`, which runs nothing, or leave it as
  `Support.Loaded` when the suite feeds it stand-ins too partial for that type.
- `Support.engine` is Lune's `Instance`, `CFrame`, `Vector3`, `Enum` and the
  rest, typed as the engine's own, so `Instance.new("Part")` is a `Part`.
  `Support.service("Workspace") :: Workspace` builds a service, which the
  engine's `Instance.new` refuses to.
- `Support.Fakes` is a map of stand-ins by name. A fake a suite builds gets a
  declared type where it is built; `unknown` for what is only passed along.
- Lune has no global `task`. Require `@lune/task`, or hand a module the
  scheduler the suite wants it to see.

Character visibility regressions cover delayed camera transparency resets at
partial and full zoom, rounding around the one-stud zoom stop, accessory-setting
changes, overlapping Hide Players state, camera handoffs, late accessories,
respawn, and cleanup. They model property signals and PlayerModule's dirty-cache
behavior with supplied fade values; the actual fade curve, smoothing, and
rendering still require Studio testing.

Covered behavior: preview cancellation and UI restoration; moving trail emission
around a stationary mannequin, walk synchronization, motion history, lifetime
fading, texture modes, geometry pooling, and cleanup; delivery readiness and retries;
everpresent lighting activation across tower transitions; the tower damage
remote matching the v6 kit's handler; tower-rush split timing and stale completions; recovery of
touch/completion debounces after exceptions.

The ClientInput suite pins the checks every server feature runs on what a client
sent: NaN and both infinities against every numeric guard, wrong types, the
name and entry caps, and which values are clamped into range against which are
dropped. It exists because a playtest cannot send a malformed message -- the
only sender is the kit's own client -- and because NaN passes every range
comparison, so the value most likely to reach a profile is the one nothing else
would catch.

The Elo suite states its properties rather than its numbers: adding a clear
never lowers an Elo and a duplicate never raises one, a tower `k` tiers harder
is worth exactly `growth^k` of the easier one, and one Catastrophic outweighs a
hundred Easy towers. It also pins the two curve values everything else composes
from, the Config guards by the message an author would read, the rebuild that
re-values a saved number when a tower's difficulty changes, the migration
crediting existing history exactly once, and the award path -- a loading profile,
a rolled-back transaction, and boosted, debug and Practice runs earning nothing.
Towers this game no longer names, or rates out of range, are reported rather than
silently counted.

The FarMessages suite puts every far message rule to the composer: a share of
the checkpoints reaching each level, marked checkpoints replacing the shares, a
tower's set over its type's over its difficulty's, the runs and endings Config
leaves out, a run faster than the minimum time allows, and every placeholder
filled. It checks the shipped Config for problems, including a placeholder
neither shipped message can fill, and that a far run is said in the server's
chat -- prefixed, escaped, in its difficulty's colour and the plain font --
and on Discord only once asked, never as the server closes, and never for a
player with Disable Progress Message on or a save not yet loaded. It cannot
see the chat window or Discord: how the line draws is a playtest's to show,
and whether the post arrives and how its emoji renders a published game's.

The WebCalls suite covers the two places the kit talks to something outside
Roblox, neither of which shows a symptom inside the game: a webhook post and a
badge award are both retried when the request errors, and a badge is *not*
retried when Roblox answers that it was not awardable, because asking again
cannot change that. It also pins one anti-cheat report per offence -- several
limbs touch a winpad before a kicked player disconnects, and the report used to
post for each of them while the kick happened once. `task.wait` is stubbed, so
the backoff is asserted by what it was asked to wait rather than by waiting.

The AdminRoles suite covers who has which staff role and what each role may
run, none of which Studio can show: `allowStudio` gives every tester the top
role, so a group rank read wrongly or a command falling open looks fine in every
playtest. It pins the order a role is decided in -- user ID, group rank, the
game's owner -- the command-then-group-then-top-role lookup, that a rank of 0 is
never a role's rank, the refusal each case gets, who may kick whom, and that a
Config from before roles still gives its userIds everything. The group service
is a fixture, so a real group's answer is still a live-server check.

The RingSelect suite covers what the ring select screen works out before it
draws anything, none of which is visible in a playtest: which Area a subrealm
attaches to, and how much of an Area is beaten. A subrealm that fails to attach
draws as a missing button rather than an error, and a count is a number you have
to already know to notice is wrong. It pins the awkward shapes a fangame will
eventually write -- a subrealm above every Area, two under the same one, an Area
left at `placeId = 0` -- and the two counting rules that surprise people: an
all-jumps clear counts, and a tower rush does not, being listed beside the towers
it strings together.

It also covers per-ring lighting, where the failure is the one nobody thinks to
check: leaving a dark ring for one that says nothing about lighting has to give
the place's own look back, or every ring after the dark one is dark and it reads
as a build problem rather than a code one.

And it covers the arithmetic under the per-tower bars: a ring with more towers
than the template has room for narrows every bar so the row still fits, never
widens past the template, never goes negative, and widens each acronym label
back up about the bar's centre so it reads the same on a thin bar. Before this a
fifteen-tower ring simply ran off the screen, which errors nothing. Last, the
loading screen's tip picker never shows one tip twice running, and its dots
keep the line one length -- the label is `TextScaled`, so a line that grew by a
dot each step would change size with it.

What the fixtures cannot see is the screen itself: the clones, the camera, the
fades, the hovers, the Settings switch and the keys are all Studio.

The CheckpointState suite covers what an All Jumps checkpoint takes of the
tower and puts back, against stand-ins for the v6 framework's caches: a boost
with the time it had left, an infinite one kept infinite, a pad's left to its
pad, one picked up after the checkpoint ended, and a snapshot that survives
being loaded twice, since CharacterManager writes to the table it is given; a
v5 boost remade and run out, or set back on every value still running; a held
key held again past its cooldown; a morph returned to its button or run out;
and a pushbox moved back, respawned, or taken away, including the v5 box that
replaced the one remembered, and the encoding a saved run keeps: keys, a
used key and an open door, and a spawned box, found again by place in a tower
built afresh. It cannot see the framework itself -- whether a restored boost
redraws its bar, a key flies back to the player, or a mount lets go -- which
is a playtest on ETV6 and ETV5.

CheckpointSync connects the real checkpoint client and server through fixture
remotes. Placing more than 500 checkpoints keeps both histories and the visible
markers bounded; removing them empties both histories. A dead character adds
no checkpoint on either side. Avatar physics and input bindings still need
Studio testing.

The FpsCap suite also pins skipped rates: the keys step over every one in
either direction, stay put when nothing unskipped lies ahead, and never skip
Off; and the server keeps only offered rates from a client's list, once each,
in order.

The SavedRuns suite covers saved runs on the server, where every rule that
protects a player's slots lives, with the real SavedRunPlacement under the
service rather than a stand-in, so a moved or rebuilt tower is the module the
game runs. It pins which slots exist and who has each --
All Jumps wins, a pass, and a pass not yet on sale, which is offered to
nobody -- and that a save is built from the server's own record: its time,
boosts and tower checkpoint, the newest checkpoints past the cap, and the
last checkpoint's client objects. Autosave keeps to the run's own slot or an
empty one and says once when it has no room; a locked slot is neither saved
over nor deleted, but a win empties it like any other; leaving a run
for a saved one keeps its id, and any other end starts a new one. Loading
puts the time, tower checkpoint, rush, split and boosts back for the load the
client is told about, and a run in another place sends the player there
unless its Area is locked to them. A tower moved and turned since the save
carries its checkpoints with it, and one rebuilt in place with its spawn
moved keeps them where they were; a checkpoint now inside a wall is dropped,
and a run left with none is refused before the run the player is on ends;
tower checkpoints added below the run are credited, so the win is not refused;
a reordered rush finds its tower, and one that lost it says so. A rename
is saved as the filter returns it, and refused while the filter is down. A
delayed filter cannot edit a replacement run, but keeps newer progress for the
same run. With
every slot taken, Auto Save asks once a run about the picked slot: No leaves
it alone, Yes saves over it, and a new run is asked again. Accepting while the
tower is loading allows another prompt once it is ready. CheckpointState pins a pushbox coming
back to its place in a moved tower. What it cannot see is a real teleport and
the arrival that carries the run on, which only a published game can show.

Gifting covers overlapping username lookups, a buyer leaving during lookup,
and releasing a failed purchase prompt for retry, alongside refusal messages,
credits and notifications. Purchases and gift delivery use fixtures; no test
spends Robux or confirms live delivery.

The Modifiers suite pins what a set of modifiers pays and when one runs. The
rules: a set is written the same whichever order it was picked in, tickets
multiply and Elo adds inside Config's limits, one modifier that does not count
spoils the set, and a key that cannot be sent is never offered. The server
refuses an empty set, an unknown key, a Legit-only modifier in All Jumps, a
tower in another place, one no portal here leads to and one Config excludes,
before it ends the run the player is on. The client
starts each effect with an attempt, ends it with a restart or spectating, and
fires the hooks for a game's own. It also pins the ticket arithmetic the
server pays by and the menu shows. Elo pins a harder set raising a tower and
an easier one never lowering it; TowerRuntime pins a win naming its set and an
uncounted one paying nothing. What none of it sees is an effect itself -- a
spin, a clone, a blur -- which is a playtest.

The PersonalServers suite builds the owner's controls on the Teleport page's
Servers tab as the shipped menu has them. A personal server cannot be made in
Studio, so they never show in a playtest, and when they lived in Settings the
rebuilt menu's PSFrame became a ScrollingFrame -- which is not a Frame -- and
the tab hid from every owner with nothing in the Output. It checks the owner
sees them, found by name inside the page, that a guest does not, that a
misshapen section says so, and that a place without one is told nothing.
Whether the server knows it is a personal server is a published game's to
show.

The GoalBadges suite runs `Config > Towers.goalBadges` against the real
requirement rules Area unlocks use, since a badge cannot be given in a test and
a goal that quietly never fires looks the same as one nobody has reached. It
checks a count, a difficulty met by a harder tower, a named pair, a whole Area
with its event tower left out, All Jumps wins kept apart from Normal ones, Elo,
an entry needing two rules, and three hours in one sitting on a clock it drives,
which rejoining starts again. A badge is asked for once a session, on a win, a rush
or joining, so players who qualified before the badge existed get it. An entry
with no ID, no goal or a misspelt difficulty gives nothing. BadgeService is a
fixture, so a real badge arriving is a published game's to check.

The ReservedServers suite follows one personal server across several servers
sharing a MemoryStore, since Studio cannot teleport at all. The kit makes the
server's ID itself and sends players with `ReservedServerId`, never the
deprecated access code. The suite checks that the same ID keys the share code,
the lag free list and the owner's way back, and that the new server takes the
record as its own only when `game.PrivateServerId` is that ID. Then a friend
joins by code from the hub and the owner rejoins after leaving. Roblox's side is
a fixture: that the reserved server really reports the ID it was sent to is a
published game's to check.

The LagFree suite covers lag free personal servers, which a playtest can never
start. It reads typed lists the way both the menu and the server do -- any
case, each tower once, a name matching nothing or a tower of another Area
refused by name -- checks that a list read back from MemoryStore is believed
only in the shape the server wrote it, and runs a server's start against a
Workspace: the named towers and their portals stay, every other catalogued
tower and its portal goes, a rush keeps its portal only with all its towers,
and a folder the catalogue does not list is left alone. It also pins the two
ways it falls back to every tower -- a list naming none of the place's towers,
and MemoryStore failing three reads -- since the alternative is an empty world.
Saved runs refusing a tower or rush the server took out are in SavedRuns. The
MemoryStore is a fixture, so a real server finding its list is a published
game's to check.

Four suites run the Studio plugin's code rather than the game's. PluginConfig
checks that the plugin's list of Config modules is the real folder's exactly,
since a module it missed would go unchecked and one it expected would be
reported missing forever. PluginSource checks that an acronym Luau would not
take as a key is written quoted when a tower is added to `Config > Towers`.
PluginNumbers holds the plugin's number boxes to refusing a typo rather than
reading it as "clear this attribute", which is what `tonumber` did silently.
PluginCheckpoints checks what counts as a checkpoint folder left in a tower,
and that checkpoints shown in Workspace are still counted, so the next one
added is not numbered over an existing one. Check the plugin's windows and
buttons in Studio.

Several suites pin fixes from the 1.0.0 review whose failure is invisible in a
one-player playtest. Delivery checks that a delivery lands in the player's own
PlayerGui rather than on the Player, which every client receives, and that
the scripts, GUIs, adornments, highlights and sounds inside are switched off on
the way and back on in the client's copy.
Cosmetics checks that a failed group lookup is "unknown" rather than "not a
member", which used to unequip group rewards, and that a known rank outlives a
later failure. CompletionLookup checks that a malformed user ID reads nothing,
the same chart is read once a minute, and a low datastore budget is left alone.
WebCalls checks that a refused webhook is not asked again, that a post pings
nobody, and that a global win shows once on the server that sent it.
TowerRuntime checks that a run using a Studio test tool earns nothing.

The Leaderboards suite covers the fastest-time boards, none of which a
playtest shows, since Studio saves in Mock and never reaches an
OrderedDataStore. It covers:
- the board names, which are saved names;
- times stored as whole centiseconds and read back fastest first;
- no read spent when the budget is short;
- Mock mode never touching DataStoreService;
- requests a client could craft refused before anything is read;
- a board held for a minute, taking in a new best at once;
- the held board as the answer when a player asks too often;
- names looked up in one call per read;
- the join-time fill writing each best once and never again;
- All Jumps boards neither asked for nor filled while the mode is off;
- an erasure walking every board in both modes.
What it cannot see is Roblox's real budget and pacing under load, which only a
busy live server shows.

The fixtures do not emulate Roblox rendering, physics, or actual replication.
Before publishing, check in an isolated Studio place:

- Stay in partial zoom and full first person while walking and turning, with
  Transparent Accessories both on and off. Toggle it without zooming out, then
  leave first person; verify body, face, and accessories hide and restore.
  Repeat after a cosmetic preview, spectating, and respawn, on desktop and touch.
- Preview configured trails and auras for at least 60 seconds. Rotate and zoom;
  verify fixed mannequin position, continuously emitted/fading trail segments,
  walking motion even with a solid-color trail, and correct textures.
- Rapidly switch previews, stop during avatar loading, respawn, and enter a tower.
  Verify controls, HUD, camera, and source mannequin restore each time.
- Repeat joins with replication lag, then enter, restart, leave, and switch towers.
  Verify one complete EverpresentCOs installation persists on each client.
- Enter a tower after touching a lobby lighting changer. Test normal and purist
  entry, Practice/All Jumps restarts that retain objects, and return to the lobby.
- In ETV6, set a teleporter's `Instant` to false and its `TweenConfiguration.Time`
  to 5. Touch it in Normal mode and restart while moving. The new character
  should stay at the tower spawn after five seconds and be free to move.
- Test two players previewing independently, and tower instakill pads with and
  without Practice godmode.
- With two clients, enter and restart a tower on one and open the other's
  Explorer: nothing of the first player's tower should appear under their
  Player or anywhere the second client can see. Then check the tower still
  loads whole, its scripted objects run, and a respawn mid-run keeps them.

The security review targeted authored game runtime, including remote inputs,
preview resource limits, completion/progression, tower damage, purchase and
teleport boundaries, and lifecycle cleanup. It did not audit plugin/tooling code
or rewrite the protected EToH framework. Client-owned character physics and
client-only hazards still require broader anti-cheat design; this change does not
claim to make those server-authoritative.
