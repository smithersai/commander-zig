# Changelog

## 0.2.0

This first Smithers build follows [ashleydavis/commander-zig at 737cf11](https://github.com/ashleydavis/commander-zig/commit/737cf11a3d529780b93e222eb275fd82b35e0d23). It retains the public commander module and follows Commander.js 15.1.0.

- Update the compiler requirement from Zig 0.16.0 to 0.17.1. The fork has a distinct package fingerprint. Update the dependency source explicitly and rebuild dependent executables with the new compiler.
- Add an offline nested command comparison against both JavaScript versions used by the projects under review.
- Keep UTF-8 output valid when the split examples receive an empty separator. Show surrogate pairs as two escaped UTF-16 units.
- Fail the coverage check when a complete directory disappears from the report. Keep all relative paths anchored to the package.
