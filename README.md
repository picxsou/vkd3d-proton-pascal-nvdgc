# vkd3d-proton for GTX 10-series (Pascal): NV_dgc path restored

An unofficial, community workaround for DirectX 12 games that render with **missing
textures or missing objects** on NVIDIA **GTX 10-series (Pascal)** cards under Proton.

Tested with: **Crimson Desert** on a Clevo P65_67HSHP / Sager NP8156 laptop
(i7-7820HK, GTX 1070 Mobile, NVIDIA 580.196.07, Bazzite, GE-Proton11-16).

> This is not an official vkd3d-proton, Proton or Valve release. Use at your own risk.

## The problem

Some games use DirectX 12's advanced `ExecuteIndirect`: the GPU itself decides what to draw.
vkd3d-proton (the part of Proton that turns DirectX 12 into Vulkan) translates that with
`VK_EXT_device_generated_commands`. The NVIDIA driver does **not** expose that extension on
Pascal GPUs. It only offers the older `VK_NV_device_generated_commands`.

vkd3d-proton used to fall back to the NVIDIA extension, but that path was removed on
2026-04-08 in [`76c11d2e`](https://github.com/HansKristian-Work/vkd3d-proton/commit/76c11d2e2b90b0a46dc894508e67e2aaacc2c04d)
("vkd3d: Get rid of obsolete NV_dgc paths"). Since then, on Pascal those draws are dropped,
and the Proton log fills with:

```
fixme:vkd3d-proton:d3d12_command_signature_create: Device generated commands is not supported by implementation.
```

Older Proton versions that still have the fallback may be too old for newer games. With
Crimson Desert, GE-Proton9-27 and vkd3d-proton 3.0b both hung on the launch screen.

## The fix

This repo contains **vkd3d-proton v3.0.1 with commit `76c11d2e` reverted**, which restores
the NVIDIA fallback. When it works, the Proton log shows:

```
info:vkd3d-proton:vkd3d_bindless_state_get_bindless_flags: Enabling fast paths for advanced ExecuteIndirect() graphics (NV_dgc).
```

The same approach is used by
[BedrockOnLinux's vkd3d-proton-universal](https://github.com/Wyze3306/BedrockOnLinux/blob/main/third_party/vkd3d-proton-universal/README.md).

## Requirements

- Linux with Steam (native or Flatpak). Tested on Bazzite.
- An NVIDIA Pascal GPU (GTX 1050 to 1080 Ti) on the proprietary driver (580 series).
- **GE-Proton11-16** installed, for example with [ProtonPlus](https://flathub.org/apps/com.vysp3r.ProtonPlus).
  Another GE-Proton 11.x should also work: pass its folder name to the installer.

## Install

1. Quit Steam completely (**Steam menu → Exit**).
2. Run:
   ```bash
   git clone https://github.com/picxsou/vkd3d-proton-pascal-nvdgc.git
   cd vkd3d-proton-pascal-nvdgc
   ./install.sh                  # or: ./install.sh GE-Proton11-XX
   ```
   This creates a **copy** of GE-Proton called `GE-Proton11-16-nvdgc`, with the patched DLLs
   in it. Your original GE-Proton is left unchanged.
3. Start Steam. For the game, go to **Properties → Compatibility → Force…** and select
   **"GE-Proton11-16 + vkd3d 3.0.1 NV DGC"**.
4. Recommended **Launch Options** for GTX 10-series laptops:
   ```
   MANGOHUD_CONFIG=fps_limit=40 mangohud VKD3D_CONFIG=nodxr %command%
   ```
   - `VKD3D_CONFIG=nodxr` hides ray tracing, which Pascal has no hardware for.
   - `fps_limit=40` reduces heat. These laptops throttle at around 90°C. Remove the
     `MANGOHUD_CONFIG=... mangohud` part if you don't use MangoHud.

The first launch may sit on the game's launch screen for several minutes while shaders
compile. That's normal. To check that it isn't stuck, look at whether `vkd3d-proton.cache.write`
in the game's `bin64` folder keeps growing.

**Uninstall:** delete `compatibilitytools.d/GE-Proton11-16-nvdgc` from your Steam folder and
switch the game back to another Proton.

## Crimson Desert notes

- The game shows a "Driver update recommended" message (it wants 581.29, which Pascal can't
  get on Linux). Click **OK** and it continues. Don't add `PROTON_DISABLE_NVAPI=1`: with it,
  the game reads a fake driver version and quits.
- Suggested settings: Low preset, AMD FSR 3.1 on (Quality), ray tracing off, frame generation off.

## Verify / rebuild

- `dist/SHA256SUMS` lists the checksums of the shipped DLLs. `install.sh` checks them.
- `patches/restore-nv-dgc.patch` is the exact source change (`git revert 76c11d2e` on `v3.0.1`).
- `./build.sh` rebuilds everything from upstream source in a throwaway Fedora container
  (needs Podman or Docker). Compiler differences mean the hashes won't match exactly.

## License

- `dist/` contains binaries built from [vkd3d-proton](https://github.com/HansKristian-Work/vkd3d-proton),
  licensed under the **GNU LGPL 2.1** (see `LICENSE.vkd3d-proton`). Corresponding source:
  upstream tag `v3.0.1` (`3b10bd7a7ec6a7347e616cf8bea59333afec2255`) plus `patches/restore-nv-dgc.patch`.
  `build.sh` fetches and builds it.
- The scripts and docs in this repo (`install.sh`, `build.sh`, `README.md`) are MIT licensed
  (see `LICENSE`).

All credit for vkd3d-proton goes to Hans-Kristian Arntzen and its contributors. Please don't
report bugs from this build to upstream vkd3d-proton.
