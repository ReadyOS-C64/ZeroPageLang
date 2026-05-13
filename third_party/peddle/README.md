# Peddle

This directory vendors the Peddle MOS 65xx CPU emulator for Zag64 host-side
emulation tests.

- Upstream: https://github.com/dirkwhoffmann/Peddle
- Pinned commit: `c23e34a7e6516b284750b8c7caaa8c41948a407a`
- License: MIT, preserved in `LICENSE`

Zag64 links this dependency only into the host-emulation test runner. The main
`zag64c` compiler and the normal Zig unit-test binary remain pure Zig.

Peddle was chosen for the first host runner because it supports 6502/6507/6510,
offers instruction and cycle stepping, and was designed for C64-class emulation.
