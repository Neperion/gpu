# Security

gpu hands a program's buffers and shaders to the system's graphics driver,
so a security problem is usually one of these:

- a call that reads or writes memory of the program outside the slice it
  was given;
- a kernel or shader written in Nox that reads or writes outside its
  buffers in a debug or safe build, without `kernel_fault` saying so.

Please report those privately through GitHub's
[private vulnerability reporting](https://github.com/Neperion/gpu/security/advisories/new)
rather than in a public issue. You'll get an answer within a week.

A driver that crashes, or that lets one program see another's memory, is
its maker's to fix. Tell us too if gpu can avoid it.

Shaders are code: don't run WGSL from people you don't trust. It can't
leave its buffers, but it can keep the graphics card busy until the system
resets it.
