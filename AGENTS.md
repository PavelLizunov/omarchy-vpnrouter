# Omarchy VPNRouter contributor contract

Native QML/Quickshell plugin for Omarchy Quattro, backed by VPNRouter.Core via
VPNRouter.Headless. The owner approved full Linux feature parity, not a launcher
or a status-only prototype. Current architecture and limitations are recorded in
[plans/implementation.md](plans/implementation.md) and
[plans/current-status.md](plans/current-status.md). The backend owns the
[Protocol v1 contract](https://github.com/PavelLizunov/VPNRouter/blob/dsh/omarchy-mvp-2026-10-22/VPNRouter.Headless/README.md#protocol-specification-v1).

- Work on task branches; never push directly to main.
- Owner standing authorization (2026-11-06): after required checks pass, merge
  completed task PRs and publish their matching releases without asking again.
- manifest.json owns the plugin version; backend/bundle.json owns the separate
  backend version. Runtime changes after a release require a new plugin version.
  Keep release tags immutable; CI checks versions against fetched release tags.
- Keep GPL-3.0 provenance; do not relabel VPNRouter as MIT.
- Plugin ID `io.github.pavellizunov.vpnrouter`; manifest at repository root.
- User interface lives inside existing omarchy-shell. Never launch a second
  Quickshell or Avalonia. Use host Color/Style and existing popup lifecycle.
- Mascot icons must retain DPR-aware sourceSize, smooth filtering and mipmaps;
  see assets/README.md and tests/test-ui-brand-assets.js before icon changes.
- Secrets never appear in command arguments, logs, telemetry or test fixtures.
- One service-owned helper, bounded JSON-lines, cancellation and explicit
  unavailable/error states. No fake connected state or decorative controls.
- Preserve configured process-name casing and Core routing semantics.
- No sudo password fields, NOPASSWD, root shell or implicit network downloads
  from QML. The bundled backend package in backend/ is installed only on an
  explicit click through `bin/vpnrouter-backend install` and the root-managed
  installer. Never pass a plugin path directly to privileged pacman. An offline
  bundle needs independent system approval and the restricted runtime policy.
- No live shell restart, plugin activation, VPN connection or route mutation.
- omarchy-test is authorized for isolated exact-SHA tests and per-user SDK only.
- harness-test is control plane: no platform SDK installation/heavy builds here.
- Gemini workers own disjoint assigned files; no agents, commits or pushes from
  workers. Coordinator owns integration, source verification and Git.
- Plans and outcomes go under plans/. Tests must cover real interactions and
  failed/malformed/oversized inputs, not only source-string presence.
- Report untested runtime limits and incomplete feature parity explicitly.
