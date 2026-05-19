# Next Feature Plan: Dependency Preload Policy

## Recommendation

Dependency persistent-state save/restore is now executable. The next slice should add `.modules.policy.deps` with `.manual` and `.preload` so selected direct dependencies can be loaded into their planned REU cache slots before `main` starts.

## Scope

- Extend module policy metadata with dependency entries keyed by declared dependency id.
- Support `.manual` and `.preload` for dependencies in this slice.
- Require registry, disk manifest, disk staging, load window, and REU cache metadata for dependency preload.
- Emit startup code that calls dependency row disk loaders in dependency ordinal order.
- Keep preload as REU-cache residency only; the dependency should not become active in the C64 load window until an explicit call activates it.

## Tests To Add

- Parser/backend tests for `.modules.policy.deps`.
- Compile-fail fixtures for unknown dependency ids, unsupported modes, duplicate entries, missing manifest/staging/registry metadata, and imported policy metadata.
- Host EMU `.program_entry` fixtures proving preload success with mounted dependency payloads and failure with missing disk files.
- A visible small demo plus VICE plan proving startup preload, dependency `isLoaded`, and later ordinal dispatch.

## Boundaries

- No transitive dependency resolver.
- No runtime metadata parsing or reflection.
- No UCI/Ultimate direct loading.
- No banking or multi-window execution.
- No automatic activation from preload alone.
