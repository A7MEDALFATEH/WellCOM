# Engineering model

The four missions use synthetic teaching data. Measured depth (MD) follows the well path. True vertical depth (TVD) is an independent depth datum for the lateral. The lateral teaching approximation starts at 8,140 ft TVD at MD 12,500 ft and increases by 0.025 ft TVD per ft MD.

## Evidence, depth and placement

- **Formation tracks.** The gamma-ray and porosity samples are deterministic variations within the supplied units. Use the interpreted units to distinguish oil pay, water-bearing sandstone, existing pay, and candidate pay. Gamma ray by itself does not establish hydrocarbon saturation.
- **Casing collar locator (CCL).** The fixed casing tally defines the depth of each main CCL peak. A small reproducible variation is added to the live response. In Mission B the uncorrected display reads 4 ft deeper than the surveyed MD. Matching a live peak to its reference marker removes the +4 ft registration offset.
- **Assembly geometry.** The active center is sensor MD plus the signed sensor offset. The active span extends half its length on either side of the center. A placement is rejected if any part of that span contacts a collar exclusion band or lies outside the surveyed window. The exclusion half-width of 1.25 ft is a teaching assumption.
- **Connection geometry.** The schematic reach and damage boundary are measured outward from the same interface. All dimensions and tool profiles are illustrative. Hardness is an independent formation description. Permeability is a quantitative flow-model input.

## Vertical oil flow

The model assumes steady-state radial flow of single-phase undersaturated oil at constant outer-boundary pressure. The flowing pressure stays at least 1 psi above bubble point. Inputs are permeability *k* in md, reference net pay *h* in ft, oil viscosity *μₒ* in cP, oil formation volume factor *Bₒ* in rb/STB, well radius `r_w` and drainage radius `r_e` in ft, and pressures `p_e` and `p_wf` in psi.

```text
Δp = p_e − p_wf
D = ln(r_e / r_w)
J_ideal  = k h / (141.2 μ_o B_o D)
J_actual = k h / (141.2 μ_o B_o (D + S_t))
q_ideal  = J_ideal × Δp
q_actual = J_actual × Δp
FE       = 100 × J_actual / J_ideal
```

Productivity indices use STB/day/psi and rates use STB/day. The reference holds inputs, geometry, net pay and drawdown fixed and sets skin to zero. Both rate lines pass through zero drawdown with their respective productivity indices as slopes. Flow efficiency is the ratio of those indices multiplied by 100, so it remains defined at zero drawdown.

For connected productive intervals, the synthetic skin terms are as follows.

| Term | Synthetic value | Observed input |
| --- | ---: | --- |
| Entry | 2.0 | Productive connectivity exists |
| Limited interval | 7.0 × (1 − covered fraction) | Share of all interpreted productive MD covered by connections |
| Damaged connection | 6.0 × covered fraction × damaged fraction | Share of connected productive MD that reaches only within the damage annulus, weighted by its coverage of the productive units |

Reference net pay *h* stays constant, so limited coverage is counted in skin only. Overlapping records are split at their boundaries and use the most effective connection on each span. Repeated geometry gives no additional contribution. Mission C starts with the first productive unit fully connected. An ineffective attempt retains its existing rate at the same drawdown. Adding a connection inside damage gives a smaller improvement than reaching beyond it.

A disconnected new well has zero actual PI, rate and flow efficiency relative to a positive reference PI. Its finite skin is undefined. The validation code rejects nonpositive radial resistance and unsupported pressure conditions.

**Benchmark** at *k* = 100 md, *h* = 20 ft, *μₒ* = 2 cP, *Bₒ* = 1.2 rb/STB, *rₑ* = 1,000 ft, `r_w` = 1 ft, *Δp* = 500 psi and *Sₜ* = 3 yields *D* ≈ 6.908, reference rate ≈ 427.2 STB/day, modeled actual oil rate ≈ 297.8 STB/day and FE ≈ 69.7%.

## Lateral productivity

Mission D uses a separate synthetic segment model. Segments share drawdown, contribute independently and assume negligible wellbore friction. Each segment contributes its ideal PI times its connection factor.

```text
J_ideal  = sum(J_i)
J_actual = sum(J_i × f_i)
q_actual = J_actual × Δp
FE       = 100 × J_actual / J_ideal
```

For each segment, *fᵢ* is the connected fraction of its MD span times the average orientation factor across that connected fraction. The factor is 1.00 inside the target sector. Outside the sector it falls linearly to 0.20 at 180° from the sector center. Overlapping connections contribute only their highest factor on each shared span. HOPS rotates the same conceptual jet profile. The other lateral options have a fixed reference angle in this teaching case. Lateral modeled skin is N/A.

The scenario definitions and profiles are in [missions.json](../data/missions.json) and [tools.json](../data/tools.json). Consulted terminology and source material are listed in [references.md](references.md).
