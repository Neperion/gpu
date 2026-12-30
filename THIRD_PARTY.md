# What gpu uses of others

gpu's own files are under the MIT license (LICENSE), except the patches
named below.

| What | Whose | License | Where |
|---|---|---|---|
| [wgpu-native](https://github.com/gfx-rs/wgpu-native) v29.0.0.0 | the gfx-rs developers | MIT or Apache 2.0 | not in this repository: the first desktop build downloads it, and the program is linked with it |
| Patches to wgpu and wgpu-native | the gfx-rs developers, for the lines around the changes | MIT or Apache 2.0 | `docs/pipeline-cache/*.patch` (nothing uses them) |

A desktop program that you give to others comes with wgpu-native's library,
so its license comes along:
[MIT](https://github.com/gfx-rs/wgpu-native/blob/v29.0.0.0/LICENSE.MIT),
Copyright (c) 2021 The gfx-rs developers, or
[Apache 2.0](https://github.com/gfx-rs/wgpu-native/blob/v29.0.0.0/LICENSE.APACHE).
