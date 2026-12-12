# Repeated greeting publication

Created 2026-10-20 at the user's explicit request.

- Gist: https://gist.github.com/klumsy/3625a553f1a55bc573b45c8754bb0351
- Visibility: unlisted, shareable by link.
- Verified revision: `ba665e82269cf936ef1057a78c5bc332deb541e6`.
- Image: https://gist.githubusercontent.com/klumsy/3625a553f1a55bc573b45c8754bb0351/raw/repeated_hello_comparison.png
- Image SHA-256: `db1590a24bcc12461f069e314f8a21a192ab7b3c6e28c10bcf7a0f0c3dff5ec2`.
- Verified all 28 published files byte-for-byte against staging.
- The original console, all three buffered ZeroPage driver/module pairs, the
  shared C source, highlighted README, methodology, build/render tools, raw
  results, source-layout helper, nine PRGs, and PNG are preserved.
- No target program was executed. No timing/performance validation is claimed.

For future updates, reuse this gist rather than creating a duplicate.
`scripts/package_repeated_hello_gist.py` prepares the whitelisted local bundle;
it does not publish. The managed clone for this publication is under
`build/gist_3625a553f1a55bc573b45c8754bb0351/`. Update the image and README together. Keep
publication URLs on the chart and preserve all source variants. The Adder executable example is included with attribution and a highlighted
README listing; the handwritten assembler reference remains linked.

The latest balanced variant has typed state/control flow and 66 handwritten
module asm instructions: 1,836-byte PRG and 4,865-byte resident RAM. Mostly
high-level remains 10 instructions / 2,247 / 5,275; assembly-heavy remains
202 / 592 / 3,628. Every driver adds its own one-instruction warm-start jump.
All five prior local build artifacts retained their saved hashes.

The gist now also includes `hello-world.adder`, preserving the three executable
lines from the reference, with attribution and a highlighted README listing.
Neither the reference nor any local target was run for this update.

Updated 2026-10-21: added portable buffered C for cc65/Oscar64 plus a separate
idiomatic Oscar64 buffered alternative. The portable Oscar64 version is retained.
Final PRG/resident sizes: cc65 buffered 1,249/4,297 bytes; portable Oscar64
593/3,632; idiomatic Oscar64 656/3,702. All nine local builds and two references
are in the table/image, and complete C sources have highlighted listings. The
Adder example and every previous source/binary are preserved. All six prior
compiled PRGs retain their saved hashes. The 28 remote files, including the new
PNG and three new PRGs, were checked byte-for-byte against staging. Compilation
and static artifact checks only; no target program was executed.
