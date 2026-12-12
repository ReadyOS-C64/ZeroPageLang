# Documentation refresh

August 2026 documentation work separated three kinds of material:

- `README.md` and `docs/` describe the current user-facing contract.
- `zeropage_microcompiler_agent_spec.md` remains the architectural north star and roadmap.
- `AgentWorking/` retains implementation history, measurements, and future-agent guidance.

The public docs now lead from setup to CLI, language, APIs, ABI, memory, modules, and testing. Milestone-by-milestone proof lists remain in examples, tests, and working notes instead of the reference pages.

Dependency documentation distinguishes external tools from included third-party source. The vendored Zig parser subtree is reference-only; Peddle is test-only. The project is MIT-licensed, while vendored code retains its own notices.

CLI documentation reflects implemented commands. The reserved `test` and `size` command branches remain explicit placeholders in code, but are not advertised as working commands; the corresponding build steps are documented instead.
