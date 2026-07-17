# ComfyUI Asset Production Plan — Spaceforge Tycoon

> **Plan only — no assets generated yet.** The Godot project currently uses coded placeholders
> (colored circles, initials, drawn lines). This document is the recipe for replacing them with
> AI-generated art via ComfyUI. Generated files drop into the `assets/` folders below and get
> wired into the scenes afterwards.

## 1. Recommended setup

| Item | Choice | Why |
|---|---|---|
| Base model | **SDXL 1.0** (or **Flux.1-dev** if you have ≥16 GB VRAM) | Good stylization, strong prompt adherence |
| Style LoRA | A single "flat sci-fi game art / stylized illustration" LoRA used on **every** asset | One LoRA = one consistent art style across the whole game |
| Background removal | `Image Rembg` node (or BRIA RMBG) | Sprites need transparent PNGs for Godot |
| Upscale/downscale | `Image Scale` node to final resolution | Generate at 1024², deliver at target size |

**Core workflow graph (reused for everything):**
`Load Checkpoint → Load LoRA → CLIP Text Encode (pos/neg) → Empty Latent (1024×1024) → KSampler → VAE Decode → Rembg → Scale → Save Image`

**Global negative prompt:** `photo, photorealistic, text, watermark, signature, blurry, extra limbs, deformed, low quality`

**Global style prefix (prepend to every positive prompt):**
`stylized sci-fi game art, clean bold shapes, rim lighting, dark space palette with warm orange and cool purple accents, high detail illustration`

Fix one seed per asset once you like it, and record it in this file so assets can be regenerated.

## 2. Asset list

### 2.1 Character portraits → `assets/portraits/`
1024×1024 generation → export 512×512 PNG (transparent). Two poses each: neutral + smug (for taunt popups).

| File | Prompt core |
|---|---|
| `mashtor_n.png`, `mashtor_n_smug.png` | portrait of a rugged middle-aged space engineer, oil-stained orange jumpsuit, wrench in breast pocket, cybernetic eye, confident grin, scrapyard hangar background glow |
| `lord_y.png`, `lord_y_smug.png` | portrait of a mysterious aristocrat in a black high-collar coat and top hat, violet silk cravat, monocle with holographic glint, cold aristocratic smile, moonlit palace window |

Consistency tip: generate one hero image per character first, then use **IPAdapter (face)** referencing it for the second expression so both poses are clearly the same person.

### 2.2 Spaceships → `assets/ships/`
Side-view sprites, transparent, 1024×512 generation → 512×256 export. Same angle for all five (facing right) so they can fly along map routes.

| File | Prompt core |
|---|---|
| `comet_runner.png` | small scrappy passenger shuttle, patched hull plates, single engine, side view |
| `star_ferry.png` | boxy mid-size passenger ferry, twin engines, rows of round windows, side view |
| `void_clipper.png` | sleek needle-nosed courier ship, swept fins, glowing blue engine trail, side view |
| `nebula_cruiser.png` | luxury space liner, elegant curved hull, observation dome, side view |
| `leviathan_x.png` | colossal segmented passenger super-liner, city lights along hull, four engines, side view |

Also make a tiny 32×32 white "ship dot" glow sprite (`ship_dot.png`) to replace the drawn circles on the map.

### 2.3 Planets & stations → `assets/planets/`
Circular, transparent, 1024² generation → 256×256 export. Prompt pattern: `planet seen from space, [description], soft atmospheric glow, centered, black background`.

| File | Description |
|---|---|
| `terra_nova.png` | lush blue-green earthlike world, white clouds |
| `luna_port.png` | grey cratered moon with visible dome city lights |
| `mars_prime.png` | red desert world with terraforming green patches |
| `ceres_yard.png` | brown asteroid surrounded by shipyard scaffolding |
| `europa_station.png` | ice moon with cracked teal surface, orbital ring station |
| `titan_hub.png` | hazy amber gas moon with floating traffic lanes |
| `vega_outpost.png` | small green rocky outpost world, single beacon |
| `nyx_anchorage.png` | dark violet world, bioluminescent night side |

### 2.4 UI & screens → `assets/ui/`

| File | Size | Prompt core |
|---|---|---|
| `title_bg.png` | 1920×1080 | epic starfield with two rival spaceships crossing paths, orange vs purple engine trails, planet horizon |
| `map_bg.png` | 1920×1080 | subtle deep-space nebula, very dark, low contrast (must not fight the UI) |
| `panel_frame.png` | 512×512 (9-slice) | dark sci-fi UI panel with thin glowing border, flat |
| `icon_fleet/routes/shipyard/contracts/bank/rival.png` | 64×64 each | flat single-color glyph icons: ship / route lines / crane / scroll / vault / mask |
| `victory.png` / `defeat.png` | 1024×512 | golden trophy over planet / burning crashed ship in scrapyard |

### 2.5 Nice-to-have (later)
- News-ticker event icons (solar flare, sabotage, subsidy) — 64×64.
- Animated engine-flare sprite sheet (4 frames) for map ships.
- Ambient music + UI blips (not ComfyUI — use a DAW or an audio model; out of scope here).

## 3. Production order & effort

1. **Style lock (½ day):** pick checkpoint + LoRA, generate 3–4 test ships until the style feels right. Freeze the style prefix and LoRA weights.
2. **Ships + planets (1 day):** most visible in-game; 13 sprites.
3. **Portraits (½ day):** 4 images with IPAdapter consistency.
4. **UI pack (½ day):** backgrounds, panel, icons.
5. **Godot wiring (½ day):** swap `StarMap.gd` draw calls for `Sprite2D`/`TextureRect` nodes, add portraits to title screen and taunt news items.

## 4. Godot import notes

- Export everything as PNG with transparency; Godot 4 imports PNGs automatically.
- Keep the exact filenames above — the wiring step will reference `res://assets/...` paths.
- For the 9-slice panel, use `NinePatchRect` or a `StyleBoxTexture` with 24 px margins.
