# Changelog

gpu has no numbered versions yet: they start with Nox's first release.
Until then a program names a commit (`nox fetch --save gpu URL`), any of
which may break code. What does is marked **breaking** here.

## Unreleased

- **Typed buffers** (breaking): `gpu.Buffer(T)` knows what it holds, and
  every place and count is in items. `docs/design.md` says why, the
  README's "Buffers" how.
- `backends/` holds the desktop's and the page's halves (`native.nox` and
  `web.nox` before). Programs import `gpu`, or `gpu/upload.nox` and the
  other files beside `gpu.nox`, and none in a folder.
- `gpu.SurfaceError` has `describe`, as `gpu.Error` does.
- `queue.submit` takes any number of command buffers on the desktop (more
  than 16 stopped the program), and `pass.execute_bundles` any number of
  bundles (64).
- Every public name has a comment, so an editor can say what it is.
- The tests run on Windows for each change too (Direct3D 12), and one
  checks that nothing gpu makes is left behind.
- The README starts with a whole program, which the tests build and run,
  and lists gpu's limits.
