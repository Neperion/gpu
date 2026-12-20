# A pipeline cache for gpu (built, measured, not kept)

gpu keeps no pipeline cache. On Direct3D 12 every start compiles every
shader again (see the README's Backends section). This folder keeps the
route that removes that cost. It was built and measured, then taken out
(gpu PRs 8 and 9) because it needs gpu to carry its own wgpu-native build
for every release.

## Why gpu can't do it on stock wgpu-native

- wgpu-native's C API has no pipeline cache calls (v29 and trunk).
- wgpu's own pipeline cache works on Vulkan only. On Direct3D 12,
  `create_pipeline_cache` is a stub that holds nothing, and wgpu-core only
  accepts cache data from Vulkan adapters.
- Caching compiled shaders in gpu itself instead would need precompiled
  shaders (DXIL or SPIR-V passthrough), which wgpu-native v29 has switched
  off.

## What can be done

Three patches on wgpu-native v29.0.0.0 and its wgpu 29.0.1 crates:

- `wgpu-hal.patch`: the Direct3D 12 cache keeps compiled shaders (DXIL, or
  FXC bytecode), keyed by a hash of the generated HLSL, entry point, stage,
  shader model and compiler. A changed shader or compiler only misses.
  Also `pipeline_cache_get_data`, a validation key, and the
  `PIPELINE_CACHE` feature on D3D12 adapters.
- `wgpu-core.patch`: accepts cache headers from D3D12 adapters.
- `wgpu-native.patch`: `wgpuDeviceCreatePipelineCache`,
  `wgpuPipelineCacheGetData/AddRef/Release`, `WGPUPipelineCacheExtras`
  chained on compute and render pipeline descriptors, and
  `WGPUNativeFeature_PipelineCache` (trunk's value, 0x0003002B).

`build.sh RUST-TARGET OUT.zip` builds the patched wgpu-native in the release
zip's layout. It ran for all five desktop targets on GitHub's runners,
using the workflow in `gpu.patch`.

`gpu.patch` is gpu's side. It was made against gpu at fc3c43e. It adds:

- `Feature.pipeline_cache`
- `Device.pipeline_cache(.{ data, fallback })` and `Device.pipeline_cache_file`
- `PipelineCache.data`, `save` and `drop`
- `.cache` on pipeline descriptors (null in a page)
- `tests/cache.nox` and `shader_time --cache FILE`
- the release workflow and the build.nox entries

## What it gave

Roamstead's 21 compute pipelines on an RTX 4070 SUPER (2026-12-20), made one
after another:

| | No cache (every start) | First run, fills the cache | Warm, from the cache |
|---|---|---|---|
| Direct3D 12 (DXC) | 14.4 s | 10.6 s | 60 ms (27 ms at once) |
| Vulkan | about 0.1 s warm (driver's own cache) | 4.6 s | 55 to 117 ms |

On Vulkan the driver's own cache already makes warm starts fast, so the gain
there is small. The gain is Direct3D 12's.

## To take it up again

Offer the three patches upstream (gfx-rs/wgpu for hal and core,
gfx-rs/wgpu-native for the C API). If they land, gpu needs only
`gpu.patch`, with build.nox on a stock release. Until then, gpu would carry
its own build: `build.sh` for each new wgpu-native release.
