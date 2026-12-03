# Minion Madness

Godot 4.7 2D platformer. Campaign: Level 1 → Level 2 → El Macho boss fight. Open `project.godot` in the matching Godot editor and run the main scene.

## Remediation branches

Each branch includes its predecessors; review the incremental diffs in order. Main is intentionally unchanged.

1. `fix/batch-01-core-state` — life, score, ammo, death, pause and scene transition guards.
2. `fix/batch-02-sign-checkpoints-deathboxes` — every placed wooden sign (7 in Level 1, 4 in Level 2), persistent checkpoint activation, Level 2 poison and fall hazards, fallback world bounds.
3. `fix/batch-03-moving-platforms` — six campaign platforms use a physics-driven controller; original boss platforms stay stationary; jump buffer and coyote time.
4. `fix/batch-04-combat-feedback` — health-based damage, boss melee, raycasts, input and action feedback.
5. `fix/batch-05-regression-review` — campaign regression coverage, integration adjustments, and documentation.
6. `fix/batch-06-physics-refinement` — campaign-only acceleration, jump tuning, platform carry, and vertical lift paths.
7. `fix/batch-07-gameplay-balancing` — tile-aligned hazards, alternating lift phases, enemy obstacle handling, and campaign projectile origin alignment.
8. `fix/batch-08-visual-refinement` — existing HUD readability, campaign camera smoothing, and sound feedback.
9. `fix/batch-09-optimization` — collectible cleanup, removal of redundant killzone timers and enemy polling, and idle HUD processing.
10. `fix/batch-10-final-qa` — final static geometry correction and expanded physics regression cases.
11. `fix/batch-11-projectile-corrections` — normalize upper Vector health, campaign-only wider projectile sweep, and enemy damage feedback.
12. `fix/batch-12-level2-traversal` — three horizontal shuttles and longer vertical-lift endpoint waits.
13. `fix/batch-13-campaign-enemies-qa` — three extra Vectors, two extra Krazy Minions, adjusted Vector collision capsule and regression cases.
14. `fix/batch-14-level2-access-lift` — additional vertical access from the lower terraces to the middle route after a simplified tile-and-jump connectivity review.

## Gameplay decisions

- Death restores the last sign checkpoint (health, position, banked score and ammo). Before the first checkpoint, it restores the level-entry inventory. Each death costs one life.
- Restart Level restores entry inventory, clears sign activation and preserves the remaining lives. Start Game resets the entire run.
- A sign activates once per level attempt; revisiting an already-activated sign does not replace a newer checkpoint. A green check identifies the active sign; earlier signs show a muted check.
- Ordinary enemies use 20 damage per banana and 25 per melee swing; stomp still defeats ordinary enemies. Boss melee uses the same damage system; boss bananas remain unlimited.
- Moving-platform routes are based on tile geometry and should be adjusted only after playtesting. Level 2 uses three alternating vertical lifts, one lower access lift and three horizontal shuttles, retaining the same platform assets and map tiles. Level 1 has four active enemies and Level 2 has five; the additional enemies have bounded patrols and moderate contact damage.
- Batches 6–10 do not modify the boss scenes, boss scripts, boss HUD, boss-specific platforms or boss settings. Campaign movement changes are opted in through the Level 1 and Level 2 player instances. Shared scripts preserve their previous defaults for the boss variant.
- Level 1 retains all seven existing signs and Level 2 all four. Hazard areas cover the original poison tiles, and campaign pickup positions and map art are retained.

## Verification

Import the project in the matching Godot version, then run each test individually:

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/campaign_remediation_regression.gd
godot --headless --path . --script res://tests/campaign_projectile_regression.gd
godot --headless --path . --script res://tests/core_remediation_regression.gd
godot --headless --path . --script res://tests/combat_regression.gd
godot --headless --path . --script res://tests/health_pickup_regression.gd
godot --headless --path . --script res://tests/boss_integration_structure.gd
godot --headless --path . --script res://tests/boss_combat_regression.gd
```

These scripts are committed test cases, not a claim of passing runtime tests. Batches 6–10 were reviewed statically; a compatible Godot executable was unavailable in the editing environment. The campaign test includes actual checkpoint floor/overlap queries, platform path collision queries, movement and lift-rider checks that must be executed in Godot. No boss test expectations were changed in these batches.

Before merging, manually play both campaign levels: touch every sign, die after each sign, verify safe respawn and one lost life, test poison and out-of-bounds death, ride all ten campaign moving platforms in both directions, finish both levels, verify the Level 2 exit loads the boss arena, and test pausing. Leave boss-specific playtesting and balancing to its collaborator. Confirm movement paths and difficulty on the real map. A simplified static jump graph suggests a route from the Level 2 spawn to all four checkpoint regions and the boss exit with AccessLift installed; it does not simulate exact platform timing, input response, all tile polygons, moving-body physics, or enemy attacks. Verify those routes by playing the level. Do not merge if there are parser errors, failed tests, or unreachable jumps.
