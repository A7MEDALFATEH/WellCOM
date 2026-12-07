# Verification

The project was run from `scenes/main.tscn` in Godot 4.7.2 with the Compatibility renderer. Desktop checks used 1280×720 and 1920×1080 on Linux. The Windows x64 export uses the matching official Godot release template. Its packaged resources were checked with Godot on Linux. A Windows host was unavailable for launching the executable.

## Playthrough checks

| Case | Check |
| --- | --- |
| A · Find the Pay | Cover to Results and replay. A collar overlap at one end blocked confirmation even with the center clear. Moving the assembly cleared the band and carried the same sensor and active depths into Formation Cutaway. |
| B · Get Past the Damage | The simulated +4 ft registration error was corrected using a live CCL peak and the reference tally. At 500 psi, the short and deep profile examples produced 148.4 and 212.0 STB/day with the same placement. The rendered tunnels end inside and beyond the damaged annulus respectively. |
| C · Improve an Existing Producer | An off-target or repeated connection preserved baseline connectivity and approximately 338.5 STB/day at 500 psi. A new candidate interval increased the modeled rate to 413.5 STB/day. |
| D · Orient a Horizontal Completion | At the same 12,554 ft sensor MD and 500 psi, rotating HOPS from 0° to 100° increased the modeled rate from approximately 138.3 to 220.7 STB/day. Attempt A remained in the replay table. |

The checks also covered Guided and Challenge evidence, both marked depth boundaries, all five rotatable workshop models, press-and-hold movement and release, Pause and Resume, Restart Mission, Back, Mute, reduced motion, notes preserving progress, layer visibility, before and after with a stable camera, and replay normalization. Both editable Blender files were reopened from a separate directory and retained their packed textures and named parts.

Run the engineering assertions from an imported project using `godot --headless --path . --script tests/engineering_test.gd`. They cover the supplied inflow benchmark, zero skin, positive skin, zero drawdown, invalid radii and denominators, pressure ranges, sensor registration, collar conflicts, existing-producer connectivity, and lateral segment allocation.

## Native Godot captures

The views in each pair use the same camera and scale.

| Feature | Initial view | Changed view |
| --- | --- | --- |
| Lower the assembly | [Initial sensor position](screenshots/depth_before.png) | [Lowered assembly and depth cursor](screenshots/depth_after.png) |
| Inspect cement | [Cement visible](screenshots/layers_visible.png) | [Cement hidden](screenshots/layer_cement_hidden.png) |
| Rotate the lateral assembly | [0° bearing](screenshots/orientation_000.png) | [100° bearing at the same MD](screenshots/orientation_100.png) |
