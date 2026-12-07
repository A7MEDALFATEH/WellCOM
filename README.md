# Perforation & Efficiency Optimizer

**Well Completion and simulation**

University of Kirkuk · College of Engineering · Department of Petroleum Engineering

An offline desktop teaching simulator for log interpretation, CCL depth correlation, completion placement, and modeled oil productivity. Each of the four replayable wells uses synthetic teaching data.

![Academic cover with the University of Kirkuk and College of Engineering emblems and a live 3D cutaway](docs/screenshots/academic-cover.png)

## Run the simulator

- **Windows x64.** Extract `Perforation_Efficiency_Optimizer_Windows.zip`. Keep the `.exe` and `.pck` in the same directory and open `Perforation_Efficiency_Optimizer.exe`.
- **Editable project.** Extract `Perforation_Efficiency_Optimizer_Source.zip`, import `Perforation_Efficiency_Optimizer/project.godot` in Godot 4.7.2, then press **F6** on `scenes/main.tscn` or **F5** from anywhere in the project. Godot imports the GLBs and textures on first open.
- **Artwork.** Open `art_source/Well_Cutaway.blend` or `art_source/Workshop_Models.blend` in Blender 4.3.2. Godot uses the exported GLBs under `assets/models/`. The desktop build works offline without Blender or MCP.

## Play

1. Choose one of four cases and Guided or Challenge Mode.
2. Mark the productive interval using the supplied formation interpretation. Compare the available workshop profiles and choose a tool or oriented system.
3. Move the assembly and match the live CCL response to the casing tally. Confirm the placement after both ends of the active interval clear the synthetic exclusion bands.
4. Inspect the layers, choose the bearing in the lateral case, and apply the simulated completion. Explore the drawdown response, save the attempt, then replay a decision at the same drawdown.

**Shortcuts** · **Esc** pauses or resumes · **F1** opens How to Play · **Alt+←** goes back · **M** toggles audio

**Depth controls** · Hold **W/S** to raise or lower · **Space** stops · **[/]** steps by 0.5 ft

## Cases

| Case | Decision |
| --- | --- |
| A · Find the Pay | Fit the full active span inside the interpreted pay and clear the casing collars. |
| B · Get Past the Damage | Match the offset CCL trace, then compare shallow and deep profiles at one drawdown. |
| C · Improve an Existing Producer | Add a productive interval while retaining and deduplicating its pre-existing connections. |
| D · Orient a Horizontal Completion | Compare two bearings at the same measured depth and drawdown. |

## Verify or export

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script tests/engineering_test.gd
```

For a Windows export, install the matching Godot 4.7.2 export templates and choose the **Windows Desktop** preset. The project uses Godot's Compatibility renderer.

[Engineering model](docs/engineering-model.md) · [References and asset credits](docs/references.md) · [Verification and screenshots](docs/verification.md)
