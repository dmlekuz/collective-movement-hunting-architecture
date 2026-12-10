# Agent-Based Model of Collective Herd Movement and Hunting Architecture

This repository contains the NetLogo implementation of an agent-based model used to explore how architectural geometry shapes collective animal movement in large-scale prehistoric hunting structures.

The model investigates how simple interaction rules, combined with architectural constraints and directional pressure from human or canine drivers, give rise to distinct movement regimes and capture outcomes. It is designed to isolate **geometric effects on collective dynamics**, rather than to reconstruct specific historical hunts.

## Model overview

The model simulates a herd of moving agents (“deer”) interacting locally through cohesion, alignment, and separation rules, extended with a transient excitation (panic) state. Movement is influenced by:

- local herd interactions,
- excitation contagion and decay,
- avoidance of drivers (humans and/or dogs),
- guidance by architectural elements (walls, funnels, necks).

Architecture is implemented as static spatial constraints that bias trajectories through tangent-following avoidance rather than physical blockage. Capture occurs when agents enter a defined terminal zone downstream of the architectural structure.

The model is implemented in NetLogo 7.0 (Wilensky 1999) and builds on the NetLogo Flocking model (Wilensky 1998), adding dynamics relevant to herding, stress propagation, and spatial constraint. A full model description following the ODD protocol is given in Supplementary Information S1 of the associated paper.

## Simulation domain

The simulation domain consists of a 200 × 200 patch grid and is open. Herd agents may exit the domain freely, representing escape. The simulation terminates when all agents have either entered the capture zone or exited the domain.

## Architectural elements

- Walls are drawn as patch-based line segments (`draw-wall-line`); the configurations used in the paper are selected with the `geometry` chooser.
- Funnel arms, straight barriers, and terminal necks can be configured.
- Walls do not block movement; agents steer tangentially along them.
- A circular capture zone removes agents from the simulation and records capture events.

Architectural geometry is treated as an experimental variable.

## Parameters and experiments

Default parameters are chosen to produce stable herding behavior under baseline conditions while allowing sensitivity to spatial constraint. Typical experiments involve:

- 500 herd agents per run,
- 100 stochastic runs per architectural configuration,
- variation in wall geometry (straight walls, shallow funnels, steep funnels, with or without terminal necks).

Detailed parameter descriptions and sensitivity analyses are provided in the Supplementary Information accompanying the associated paper.

## Agents

### Herd agents (“deer”)
- Self-propelled agents with limited field of vision.
- Interact locally via separation, alignment, and cohesion.
- Maintain an internal excitation (panic) state that modulates turning, speed, and responsiveness.
- Respond to drivers and architectural elements through avoidance and guidance behaviors.

### Driver agents (“drivers”)
- Represent humans and/or dogs acting collectively.
- Do not directly control individual animals.
- Form a laterally distributed driving front behind the herd.
- Bias movement direction through avoidance-induced excitation rather than direct force.


## Model logic (high-level)

At each time step, herd agents:
- Identify nearby neighbors within a wide field of vision.
- Apply flocking rules (separation, alignment, cohesion).
- Update excitation based on local interactions, driver proximity, and impeded motion.
- Avoid drivers and steer away from them under excitation.
- Respond to walls via tangent-following guidance.
- Move according to speed scaled by excitation.
Check for capture.

Drivers reposition continuously behind the herd and maintain separation from one another.

## Outputs

During simulation, agents log activity to spatial patches, including:
- visit frequency,
- cumulative excitation,
- summed movement vectors.

At the end of each run, patch-level data are exported as CSV files for further analysis and visualization.

## Usage

1. Open the model in **NetLogo** (version compatible with NetLogo 7.0).
2. Adjust parameters via the interface or in the code.
3. Select the architecture with the `geometry` chooser and press `setup`.
4. Run simulations interactively or using BehaviorSpace for batch runs.
5. Export results for post-processing.

##### Model parameters

Model parameters are defined through a combination of interactive interface controls and fixed global variables.

Key behavioral parameters are exposed as sliders in the NetLogo interface, allowing interactive exploration of herd dynamics. These include population size, vision range, minimum separation distance, maximum turning rates for alignment, cohesion, and separation, as well as maximum speed and acceleration.

Additional parameters governing excitement (panic) dynamics, driver behavior, and architectural interaction (e.g. excitation decay, contagion strength, wall interaction radius) are defined as global variables in the model code. These parameters are held constant across experimental runs unless explicitly varied.

This separation allows core flocking behavior to be explored interactively, while maintaining stable, controlled conditions for systematic experiments reported in the associated paper.

### Defining architectural geometry and capture zone

Architectural geometry is defined procedurally by drawing wall segments onto the simulation grid. In a typical funnel configuration, two converging guiding walls are constructed upstream of a short terminal constriction (“neck”), without fully enclosing movement.

Funnel geometry is controlled by a small set of parameters (e.g. entrance width, funnel depth, neck length), and instantiated by calling a scripted procedure (`draw-funnel`) that places wall patches accordingly.

The capture zone is defined independently of wall geometry as a circular patch region located downstream of the funnel or neck. When a herd agent enters the capture zone, it is removed from the simulation and counted as captured.

### Reproducing the paper's configurations

The `geometry` chooser selects one of the seven configurations reported in the paper and sets the funnel parameters used by `draw-funnel`. Arms start at the gate (±10, −50) and run to the world edge at x = ±100:

| `geometry` | funnel depth | neck length |
|---|---|---|
| `baseline` | no walls drawn | 25 (capture-zone position only) |
| `straight` / `straight-neck` | 0 | 0 / 25 |
| `shallow` / `shallow-neck` | 75 | 0 / 25 |
| `steep` / `steep-neck` | 125 | 0 / 25 |

The BehaviorSpace experiment `configurations-diagnostics` runs all seven (100 runs each). With the same random seed, the instrumented model reproduces the originally submitted version (tag `1.0.0`) run for run.

## Diagnostics

Diagnostic variables record what happens to each animal. They do not change model behaviour and do not use the model's random-number stream:

- `wall-crossings`: the number of steps whose path crosses a drawn wall line, so that the animal ends up on the other side of it.
- `captured-clean` / `captured-crossed`: captured animals that never crossed a wall line, and captured animals that crossed at least one.
- `exited-clean` / `exited-crossed`: animals that left the domain without crossing a wall (around the wall ends or through open space), and animals that left after crossing one.
- `capture-excitement-sum`: the sum of excitement at the moment of capture. Divide by `killed-count` for the mean.
- `max-occupancy`: the maximum number of animals sharing one patch at the end of any tick.

### Impermeable-wall control

The `solid-walls?` switch (off by default) cancels any step that would cross a wall line, turning walls into physical barriers. It exists only as a control condition, to compare against the default permeable, tangent-following walls (BehaviorSpace experiment `solid-wall-control`).

### Population sensitivity

BehaviorSpace experiment `population-sensitivity-r100` runs 50 / 250 / 500 / 1000 animals in the straight and steep configurations (100 runs each).

### Sensitivity and permeability experiments

`wall-turn`, `excitement-contagion` and `wall-radius-factor` (wall sensing range = `vision` × factor) are sliders so BehaviorSpace can vary them. Their defaults (35, 0.15, 0.5) are the values used in the paper.

- `sensitivity-r100`: `vision` {11, 15, 20} × `wall-turn` {25, 35, 46} × `excitement-contagion` {0.1, 0.15, 0.2}, straight and steep configurations, 100 runs each.
- `permeability-sweep-r100`: `wall-turn` {10, 20, 35} × `wall-radius-factor` {0.15, 0.3, 0.5}, straight, shallow and steep configurations, 100 runs each. It measures how capture and wall crossings change as walls become easier to pass.
- `coupling-sensitivity-r100`: maximum alignment turn {0, 4.25, 8.5} × maximum cohesion turn {0, 3.75, 7.5}, straight and steep configurations, 100 runs each.
- `vision-A-5` … `vision-A-35`: perceptual range `vision` {5, 10, 15, 20, 25, 35} with the wall sensing range held at 7.5 patches (`wall-radius-factor` = 7.5 / `vision`); `vision-B`: the same values with the reference coupling (`wall-radius-factor` 0.5). Straight, steep and steep-neck configurations, 100 runs each.

The experiments without the `-r100` suffix (25 runs each) are the earlier versions, kept for reproducibility of the first submission. The round-2 analyses, with their pre-registration, are in `analysis/r2/`.

### Running the batches

`./run_batches.sh` runs every experiment headless (macOS, NetLogo 7.0.3) and writes one table per experiment to `results/`. Pass experiment names to run a subset. `run_r2_overnight.sh` and `run_r2_rest.sh` run the round-2 (100-run and perceptual-range) experiments. The `export-patches?` switch (on by default) writes a per-run patch CSV; the batch experiments turn it off.

## Scope and limitations

This model is intended to explore **generic principles of collective movement under architectural constraint**. It does not:
- model species-specific cognition or learning,
- reconstruct particular archaeological events,
- include three-dimensional terrain or long-term landscape dynamics.

Results should be interpreted as **transferable dynamical principles**, not as direct historical reconstructions.

## Citation

If you use or adapt this model, please cite the associated paper and this software (see `CITATION.cff`):

Mlekuž Vrhovnik, D. Modelling architectural guidance in hunting traps: An agent-based approach. *Journal of Computer Applications in Archaeology* (in revision).

Please also cite NetLogo (Wilensky, U. 1999. NetLogo. http://ccl.northwestern.edu/netlogo/) and the Flocking model (Wilensky, U. 1998. NetLogo Flocking model. http://ccl.northwestern.edu/netlogo/models/Flocking).

## License

CC BY-NC-SA 3.0 (see `LICENSE`). The models are derived from the NetLogo Flocking model (Wilensky 1998), which is licensed under CC BY-NC-SA 3.0; because that licence is share-alike, this repository is distributed under the same licence.

## Author

Dimitrij Mlekuž Vrhovnik  
University of Ljubljana, Faculty of Arts  
Department of Archaeology
dimitrij.mlekuz@ff.uni-lj.si

## Funding

Slovenian Research and Innovation Agency (ARIS), research programme Archaeology (P6-0247); University of Ljubljana preparatory project MATRES – MATerial RESilience in Times of Environmental and Social Change.
