# Engineering references and asset credits

## Engineering references

- **Perforating and formation damage.** Perforations create a flow path through casing and cement to productive rock. The historical bullet comparison and the use of longer tunnels to reach beyond a damaged zone follow the conceptual background in Tony Smithson's Oilfield Review article. Actual performance depends on the reservoir and the completion design. [SLB, The Defining Series: Perforating Fundamentals](https://www.slb.com/resource-library/oilfield-review/defining-series/defining-perforating)
- **Depth correlation.** A casing collar locator identifies changes at casing connections. The distance between the sensor and the active completion interval matters. Gamma ray measures natural radioactivity and aids formation correlation. Use the supplied interpretation together with the tracks to identify the productive interval. [Brad Hansen, Devon Energy, Casing Perforating Overview, slides 21–22, hosted by the US EPA](https://www.epa.gov/sites/default/files/documents/casingperforatedoverview.pdf#page=21)
- **Horizontal orientation.** Baker Hughes describes HOPS as a system for orienting perforations in deviated and horizontal wells. The simulator applies this directional control to a synthetic geometric profile. [Baker Hughes, Horizontal Oriented Perforating System](https://www.bakerhughes.com/integrated-well-services/integrated-well-construction/completions/perforating/tubingconveyed-perforating/horizontal-oriented-perforating-system-hops)
- **Abrasion and laser comparisons.** Laboratory research provides the context for the workshop's abrasive-waterjet and experimental laser choices. The illustrated tunnel lengths and inferred outcomes are synthetic. [Processes, Lab Experiments for Abrasive Waterjet Perforation and Fracturing in Offshore Unconsolidated Sandstones](https://doi.org/10.3390/pr11113137) · [U.S. DOE NETL, Application of High Powered Lasers to Drilling and Completing Deep Wells](https://www.netl.doe.gov/node/3736)
- **Oil inflow.** The vertical cases use the single-phase steady-state form of the radial flow equation, constant outer-boundary pressure, and a natural log of the drainage-to-wellbore radius ratio. The field-unit factor is 141.2. Positive modeled skin adds flow resistance. The reference uses zero skin at the same geometry and drawdown. [L. P. Dake, Fundamentals of Reservoir Engineering, §6.3 and eq. 4.27](https://portal.tpu.ru/SHARED/n/NAV281087/eng/academics/Tab/Fundamentals%20of%20Reservoir%20Engineering%20%28L.P.%20Dake%29.pdf#page=199)

All missions, casing tallies, log values, collar exclusion bands, targets, connection profiles, skin mappings, and segment factors are **synthetic teaching cases**. Well geometry is illustrative and radially exaggerated. The horizontal case assumes common drawdown, independent segment contributions, and negligible wellbore friction. Its productivity sum is a teaching model specific to this project.

## Institutional artwork

Both emblems use original PNGs served by the University of Kirkuk. Their shape, color, and native alpha are preserved. The marks identify the institution and college on the academic cover and remain the property of their respective owners.

- `assets/logos/university.png` contains the standalone arch-and-derrick emblem used on the university homepage. [University of Kirkuk homepage](https://uokirkuk.edu.iq/ar/) · [Original emblem PNG](https://uokirkuk.edu.iq/ar/images/logo/krk1.png)
- `assets/logos/college.png` contains the orange engineering emblem shown in the College of Engineering website header. [College of Engineering homepage](https://uokirkuk.edu.iq/eng/index.php/ar/) · [Original emblem PNG](https://uokirkuk.edu.iq/eng/images/logo/eng.png)

The well and workshop geometry, material artwork, and simulator diagrams were created for this project.

## Interface assets

Barlow Semi Condensed and IBM Plex Mono are distributed under the SIL Open Font License 1.1. Copies of the licenses are in `assets/fonts/`. The interface audio is synthesized in Godot. [Barlow license](../assets/fonts/Barlow-OFL.txt) · [IBM Plex Mono license](../assets/fonts/IBM-Plex-Mono-OFL.txt)

The Version 2 surface field, dawn sky, map, and new playback visuals were created for WellCOM. IBM Plex Sans Arabic is distributed under the SIL Open Font License 1.1. [IBM Plex Sans Arabic license](../assets/fonts/IBM-Plex-Sans-Arabic-OFL.txt)
