# Contributing to gpu

Thanks for looking. gpu is one of the libraries of the
[Nox](https://github.com/Neperion/nox) project and follows the same rules:
[Nox's CONTRIBUTING.md](https://github.com/Neperion/nox/blob/main/CONTRIBUTING.md)
says how changes get in, and what we ask of those written with AI tools.
[What a Nox library promises](https://github.com/Neperion/nox/blob/main/docs/reference/libraries.md)
is the quality bar a change is held to.

## What helps most

1. **A shader or a frame that comes out wrong.** Say the system, the
   graphics card, its driver and the backend (`adapter.info` has all of
   them), and send the smallest program that shows it. A kernel that gives
   another result on the GPU than on the processor is the best kind.
2. **Cards and systems nobody tried.** Run the tests and say what they
   print. The README lists what has been tried.
3. **A call that is harder to use than in WebGPU.**

Before a large change, open an issue: [docs/design.md](docs/design.md) says
what was chosen and why.

## Testing

In gpu's folder, with `nox` on the `PATH`:

```sh
nox run tests/compute.nox              # and the others: the README's Tests lists them
nox run ../nox/tools/library.nox       # comments, format, warnings, files (a clone of Nox beside gpu)
```

Without a graphics card, Mesa's lavapipe runs them on the processor
(`VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json`). A change to
kernels or drawings needs a case in `tests/kernels.nox`,
`tests/kernel_cases.nox` or `tests/shaders.nox`, which compare the GPU
with the processor. A fix needs a test that fails without it.

GitHub runs the tests on Linux (x86-64 and ARM), macOS, Windows, Chrome,
Firefox and Safari for each pull request.
