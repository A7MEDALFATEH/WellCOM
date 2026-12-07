# Perforation & Efficiency Optimizer

**Well Completion and simulation**

University of Kirkuk · College of Engineering · Department of Petroleum Engineering

**WellCOM 2.0** is a bilingual engineering adventure. Take an assignment at the Kirkuk training field, interpret a well log, lower a tool, and see how your completion changes the modeled flow.

[الدليل العربي](docs/guide-ar.md) · [Download the Windows and source archives](https://github.com/A7MEDALFATEH/WellCOM/releases/latest)

![WellCOM opening screen and an original 3D training field at dawn](docs/screenshots/v2/cover-en.png)

## Run the simulator

- **Windows x64.** Extract `Perforation_Efficiency_Optimizer_Windows.zip` and run `Perforation_Efficiency_Optimizer.exe` with the matching `.pck` beside it.
- **Editable project.** Extract `Perforation_Efficiency_Optimizer_Source.zip`, import `Perforation_Efficiency_Optimizer/project.godot` in Godot 4.7.2, and press **F5**. Godot imports the GLBs and textures on first open.
- **Language.** Choose **العربية** or **English** from the header. Switching during a mission keeps the active case, depth, and saved attempts. The next launch remembers your language, sound, and motion settings.
- **Artwork.** Open `art_source/Surface_Field.blend`, `art_source/Well_Cutaway.blend`, or `art_source/Workshop_Models.blend` in Blender 4.3.2. The desktop build uses the exports in `assets/models/` and runs offline.

## Play

1. Choose a well from the field map and start in Guided or Challenge Mode.
2. Click the well logs to mark the productive layer. Rotate the workshop tools and compare the connection profiles.
3. Lower the assembly and match the live casing collar locator response to the reference. Clear both ends of the active interval before confirming.
4. Inspect the rock layers, choose the lateral bearing where applicable, and apply the completion. Reveal the connections and compare before and after from the same view.
5. Scrub the inflow chart or change the drawdown slider. Save the result, retry a decision, and compare both attempts at the same drawdown.

**Esc** pauses or resumes · **F1** opens How to Play · **Alt+←** goes back · **M** toggles audio

In the depth console, hold **W/S** to raise or lower, **Space** to stop, and **[ / ]** to step by 0.5 ft. Toggle **Track Sensor** to follow the assembly. **Motion: Reduced** limits camera animation and visual effects.

## Wells

| Case | Decision |
| --- | --- |
| A · Find the Pay | Fit the active span inside the interpreted pay and clear the casing collars. |
| B · Get Past the Damage | Match the offset CCL trace, then compare short and deep profiles at one drawdown. |
| C · Improve an Existing Producer | Finish a new interval while retaining the productivity of the existing connections. |
| D · Orient a Horizontal Completion | Compare bearings at the same measured depth and drawdown. |

## Verify or export

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script tests/engineering_test.gd
godot --headless --path . --script tests/localization_test.gd
godot --headless --path . --script tests/ui_smoke.gd
```

For a Windows export, install the matching Godot 4.7.2 templates and select the **Windows Desktop** preset. The project uses the Compatibility renderer.

[Visual walkthrough and verification](docs/verification.md) · [Engineering model](docs/engineering-model.md) · [References and asset credits](docs/references.md)
