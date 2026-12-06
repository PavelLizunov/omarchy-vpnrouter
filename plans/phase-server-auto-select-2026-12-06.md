# Choose a server automatically in Omarchy

Add a one-shot Servers action backed by protocol v1 `servers.autoSelect`. The
backend owns verification and selection. The panel shows the action only when
the current snapshot advertises `serverAutoSelect` and keeps the manual
selection when verification fails.

Exercise the existing serialized transport and the real Servers pane with an
inert backend. Cover old snapshots, in-flight feedback, a failed check, and
refreshing the exact selected row after success. Do not activate the plugin,
restart the live shell, connect the VPN, or edit routes for this check.

The action shows progress while the request is active. Cancel targets that
request ID, including when the backend reports a connection transition. A
successful check clears the search and refreshes the server list. The list's
selected flag identifies the exact row even when server names are equal. The
refresh starts at the first page, with additional rows available through Load
More. Manual row actions are disabled during auto-selection.

Verification passed: 14 Node UI suites, 42 isolated packaging checks, eight
actual-QML cases at 400 × 560 (Auto-select, Servers import, keyboard and row
probes in EN and RU), plugin validation, and `git diff --check`. The QML
tests ran offline with an inert backend. The x86_64 Arch package from VPNRouter
commit `1f8a59fbd8e9b0a59c431e59b8c12238013b1e8c` passed the installed Arch
smoke in [CI](https://github.com/PavelLizunov/VPNRouter/actions/runs/47621768593).
The bundled binary advertised the capability and returned
`no_verified_server` for an empty subscription list in an isolated NDJSON check.
Live selection with a subscription and VPN traffic remains unverified.

The Omarchy candidate version is `2.51.4-r2`. The version gate accepts
rolling `-rN` tags and compares the revision numerically. The Arch package
keeps its pacman version and bundles sing-box-vpnctl `1.14.7-vpnctl.1`.
Its Linux build matches the source revision and build tags of the Windows
core from VPNRouter `v2.51.4-r3`. That desktop and Android release also uses
`1.14.7-vpnctl.1` for the Linux, macOS, and Android runtime packages.
