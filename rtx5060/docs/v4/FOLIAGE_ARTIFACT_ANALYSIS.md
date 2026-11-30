# Phase 4 — Foliage & Particle Opaque-Triangle Artifact Analysis

## 1. Visual Symptom
In V3 gameplay (confirmed by user screenshot `media_1796006329792_972cf262.jpg`), tree/bush leaf clusters and particles render as **large opaque grey/white angular triangles and quads**.

## 2. Verified Code Root Cause
1. In `crates/victory-gpu/src/descriptor/host.rs` (`neutral()`), the 1×1 `DXGI_FORMAT_R8G8B8A8_UNORM` neutral stand-in texture was initialized with:
   ```rust
   std::ptr::write_bytes(data, 0x80, 256);
   ```
   This wrote **`RGBA = (128, 128, 128, 128)` = `(0.502, 0.502, 0.502, 0.502)`**.
2. Standard alpha-tested / alpha-clipped foliage leaf cards (`clip(alpha - 0.5)` / `alpha < 0.5 → discard`) and alpha-blended particles evaluate **`0.502 >= 0.5` → PASS (OPAQUE)**!
3. Therefore, **every single alpha-masked foliage card and particle billboard whose texture was waiting in the upload queue rendered as a solid opaque grey triangle/quad**.
4. In V3, two factors amplified this catastrophically:
   - `VICTORY_HOLD_UNTIL_READY=1` wrote `neutral_for()` into waiting slots **8,948,045 times** (~6,000/sec).
   - `VICTORY_POOL_GATE=1` + `VICTORY_TEXTURE_ROOM_PERCENT=85` + 1,047 MB of texture pool fragmentation starved texture uploads (`tex_wait_no_room = 21,519`, `tex_wait_no_place = 10,941`), leaving foliage and particle textures stuck on `neutral()` for extended periods.

## 3. V4 Fix (Commit `79d0973f`)
- Changed `neutral()` to initialize its 1×1 RGBA texel to **`[0x80, 0x80, 0x80, neutral_alpha()]`** where `neutral_alpha()` defaults to **`0x00`** (configurable via `VICTORY_NEUTRAL_ALPHA=0..255`, set `128` for legacy behavior).
- **Effect:**
  - Opaque geometry (roads, walls, vehicles) ignores alpha and continues receiving neutral mid-grey `(0.502, 0.502, 0.502)` instead of solid black.
  - Alpha-tested foliage/leaves (`alpha = 0.0 < 0.5 → discard`) and alpha-blended particles (`src_alpha = 0.0`) are cleanly transparent/discarded until their real texture lands, eliminating opaque grey angular triangles/quads.
- **Shader Translator Compatibility:** No shader translator changes were required; `VICTORY_TRANSLATOR` hash remains 100% compatible with the existing shader cache.
- **A/B Verification Switch:** `PLAY_DIAGNOSTIC.cmd` supports `set DISABLE_FG=1` to isolate base rendering from DLSS-G Frame Generation if needed.
