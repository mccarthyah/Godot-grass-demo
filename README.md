# Godot Grass Demo

A realistic grass field demo for **Godot 4.2+** (Forward+), with fully
shader-driven wind and on-screen controls for **wind strength**, **wind
direction**, wind speed and grass density.

![Godot 4.2+](https://img.shields.io/badge/Godot-4.2%2B-blue)

## Features

- **30,000 grass blades to start** (scalable to 260,000 with the density
  slider), split into a 6×6 grid of `MultiMesh` chunks that the renderer
  frustum-culls — off-screen grass costs nothing.
- **Realistic bending**: each blade bends along a circular arc (constant
  curvature) so it leans over without stretching, with per-blade random phase,
  stiffness, height, width, tilt and yaw.
- **Layered wind**:
  - a large-scale **gust field** (smooth value noise) that travels across the
    meadow along the wind direction,
  - a medium **fine-noise** variation layer,
  - a per-blade **flutter** so blades don't move in lockstep,
  - a barely-visible idle shimmer so the field never looks frozen.
- **Natural-looking meadow**: noise-driven bare patches, fertility-driven
  height variation, feathered field borders, per-blade colour tinting, root
  ambient occlusion, backlit warm sun, sky ambient light and distance fog.
- **Controls panel** with sliders, live values, a rotating compass and
  one-click presets (Calm / Breeze / Windy / Storm).
- **Free camera** to fly around the field.
- **Easy on the GPU**: 1280×720 default window, 2× MSAA, capped shadow
  distance and no grass shadow casting — with clear knobs to scale up.

## Running the demo

1. Open this folder with **Godot 4.2 or newer** (Project Manager → *Import* →
   select `project.godot`).
2. Press **F5** (or the *Play* button) to run the main scene.

## Controls

### Wind panel (top-left)

| Control          | What it does                                              |
|------------------|-----------------------------------------------------------|
| **Wind strength**| 0 % (still) → 100 % (storm-force bend)                    |
| **Wind direction**| Compass bearing the wind blows *toward*: 0° = north, 90° = east |
| **Wind speed**   | How fast gusts travel and blades flutter (0 → 3×)         |
| **Grass density**| Number of blades (10 k → 260 k; rebuilds the field)       |
| **Presets**      | Calm / Breeze / Windy / Storm — one-click combinations    |

### Camera

| Input                    | Action                                   |
|--------------------------|------------------------------------------|
| **Click** the 3D view    | Capture the mouse (look around)          |
| **Mouse**                | Look around (while captured)             |
| **W A S D**              | Move                                      |
| **Q / E**                | Move down / up                            |
| **Shift**                | Move faster                               |
| **R**                    | Reset the view                            |
| **Esc**                  | Release the mouse                          |

## How it works

```
project.godot            Project config (Forward+, 720p, 2× MSAA)
scenes/main.tscn         Entry scene (just a root node + script)
scripts/main.gd          Builds sky, sun, ground, rocks; wires UI ↔ grass
scripts/grass_field.gd   Blade mesh + chunked, frustum-culled MultiMeshes
scripts/wind_ui.gd       The controls panel (sliders, presets, FPS)
scripts/compass_control.gd  The little compass rose widget
scripts/free_camera.gd   Fly camera
shaders/grass.gdshader   All of the wind + colour magic
```

### The wind model

The vertex shader computes, per blade per frame:

1. **Gusts** — a value-noise field sampled at the blade's world position,
   scrolled along the wind direction over time and sharpened into gust bands.
2. **Flutter** — a sine wave with a random per-blade phase and frequency.
3. A combined **bend amplitude** `amp`, scaled by the UI's wind strength.
4. The amplitude is converted to a **tip bend angle** and applied as a
   circular arc: `x = (1 - cos(k·h))/k`, `y = sin(k·h)/k`, which preserves
   blade length while bending it over.
5. The wind direction is rotated into each blade's local space, so blades
   always bend downwind no matter which way they face.

Colour work (root darkening, tip lightening, per-blade tint variation,
softened normals) happens in the fragment shader, and the material uses
Godot's default lighting path, so it receives the sun, sky ambient light and
fog automatically.

## Tuning

All look-and-feel constants live in two places:

- `shaders/grass.gdshader` — blade colours (`color_base`, `color_tip`),
  colour variation, gust size/strength, bend angle scale.
- `scripts/grass_field.gd` — field size, chunk size, blade
  width/segments, height range, patch noise thresholds, density limits.

## Performance notes

Tuned to start light and scale up:

- **Chunked, culled grass**: the field is split into 6×6 m chunks, each its
  own `MultiMesh` with its own AABB, so the renderer frustum-culls chunks
  outside the view — looking away from the field or along the horizon skips
  most of the vertex work. A full field is at most 36 draw calls.
- **Resolution**: the window starts at 1280×720 with 2× MSAA — the biggest
  levers on fragment cost. Raise them in `project.godot`
  (`display/window/size/viewport_width/height` and
  `rendering/anti_aliasing/quality/msaa_3d`; `0`=off, `1`=2×, `2`=4×).
- **Render scale**: for more headroom, set `rendering/scaling_3d/scale`
  (e.g. `0.75`) to render the 3D view at lower resolution and upscale,
  while the UI stays sharp.
- **Shadows**: grass never casts shadows (expensive and barely visible at
  this scale); the sun's shadow distance is capped at 70 m so only nearby
  ground and rocks are shadowed.
- **Density**: the demo starts at 30 k blades — raise the **Grass density**
  slider as far as your GPU allows (ceiling 260 k). Blades are ~14
  vertices each, so cost is vertex-bound and scales roughly linearly with
  density.
- The FPS counter (bottom-left) updates twice a second so you can compare
  settings directly.
