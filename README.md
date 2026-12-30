# VPNRouter for Omarchy Quattro

Native QML panel and bar widget for VPNRouter, running inside the Omarchy shell.
Some Linux desktop features are still unavailable. See [known limits](plans/current-status.md).

[Русский](README.ru.md) · [Releases](https://github.com/PavelLizunov/omarchy-vpnrouter/releases) · [Current status](plans/current-status.md)

[Version **2.54.1**](docs/releases/2.54.1.md) updates the service that
manages your VPN connection. AmneziaWG profiles can share an address and
port while keeping distinct settings. Update both the panel and the
[Arch package](backend/bundle.json), then reconnect.

The plugin runs **unsandboxed inside the shared `omarchy-shell` process with your
user permissions**. Its code and dependencies have that same access; Marketplace
validation is not a security audit. See the [Omarchy execution model](https://plugins.omarchy.org/develop.html).

## Install

Requires Omarchy Quattro on x86_64.

```bash
omarchy plugin add https://github.com/PavelLizunov/omarchy-vpnrouter --enable
```

First have an administrator install the trusted, restricted `vpnrouter-headless`
system package separately. Desktop use of its network runtime requires an
existing local administrator in `wheel`. Do not grant administrative access
just to enable VPN use.

For an update the administrator approves the next package digest through
an independent channel. Reopen the panel, disconnect, press **Update VPN
component** and confirm in the system prompt. The system installer checks
a private copy of the archive that the plugin cannot modify. Without approval
the panel cannot install the update. A checksum from the plugin alone cannot
authenticate the package.

The first startup can take about 30 seconds. Settings and subscriptions are
preserved. Reconnect after the upgrade. If you used `setup --backend-dir`,
follow the [upgrade steps](docs/guide.md#upgrading-an-existing-installation) first.

A copy installed earlier without git must be removed first:
`omarchy plugin remove io.github.pavellizunov.vpnrouter --yes`.

Manual installation: see the backend's [package instructions](https://github.com/PavelLizunov/VPNRouter/blob/main/packaging/arch/README.md),
then install the plugin from this repository at the reviewed commit:

With the coordinated user-service backend, the plugin starts the systemd
user service and attaches to its private socket. A shell restart detaches the
UI while the service retains the session. With an older package or plugin-local
payload, stdio fallback still stops the backend and drops an active connection.
The panel restores the live server, connection duration and TUN byte totals
on reattach. See the [session contract](plans/session-lifetime-candidate.md).

For an existing installation, follow [the upgrade sequence](docs/guide.md#upgrading-an-existing-installation) before replacing either component. A plugin-local backend takes priority over the Arch package and keeps stdio lifetime until removed.

```bash
id=io.github.pavellizunov.vpnrouter
plugin_dir="$HOME/.config/omarchy/plugins/$id"
mkdir -p "$plugin_dir"
git archive HEAD | tar --exclude='tests/fixtures/penguin_mascot_tile.png' -x -C "$plugin_dir"
omarchy plugin validate "$plugin_dir"
omarchy-shell shell rescanPlugins
omarchy plugin enable "$id" --section right
omarchy restart shell
omarchy plugin list --json
```

Use a real directory. The launcher uses the installed system backend when no
plugin-local payload exists. Copying files does not provision sing-box or enable
VPN connectivity. The optional [local backend setup](docs/guide.md#installation--setup)
requires Python 3 and a trusted publish directory; setup does not download binaries.

If network permissions are missing, reinstall the trusted system package on
a filesystem supporting extended attributes. Do not assign capabilities by
hand. Routine connections do not prompt for a password.

Settings can be saved once loaded from the service. Editing another field
preserves Strict DNS. If the settings have changed in the meantime, press
Refresh and check the values before saving again.

## Interface tour

[English video](docs/media/omarchy-tour.en.mp4) · [Русское видео](docs/media/omarchy-tour.ru.mp4)

A 24-second recording of the real QML interface with sample data covers Home and
all advanced sections. It is not a recording of a live VPN connection.

## Use

Click the bar icon to open Home. With an enabled subscription, click **Auto-select**
next to **Connect** to check servers over HTTPS and connect in one step.
**Connect** uses your current selection. If the VPN is already running,
**Auto-select** can switch servers and interrupt open connections. Failed
checks keep the current choice. The button requires the matching service
and is hidden for custom configurations and Super-strict mode.
Home keeps the connection action, status and current server above its scrolling
navigation. Server rows scroll below a fixed search field, and import actions remain reachable
when error details expand. Settings keeps Save
and Revert at the bottom of the visible page. On short screens the extra Home
emblem is hidden and routing controls remain in the scrolling area.

Right-click the icon toggles the connection; middle-click refreshes status.
Advanced sections expose servers, subscriptions, apps, routing rules, app groups,
custom configs, settings, diagnostics and the free pool. App groups show concrete
processes and let you select several groups or individual apps using the same
include list as Applications. They are not VPN server presets and do not limit
All traffic mode or edit the All except selected bypass list.

With the coordinated backend, Applications shows system bypass processes
separately: `tailscaled` and `tailscale` stay direct, including in All traffic
mode. The Tailscale IPv4 range is excluded even before its adapter starts.
This source change does not establish recovery on the reporting laptop.

The language control switches EN/RU/AUTO. Tab moves focus; Escape closes the
panel. Multiline editors use Ctrl+Enter to submit. In **Servers**, **Auto-select**
checks eligible subscription servers over HTTPS and selects the fastest one
that responds within the probe window. Your current selection is kept if all
checks fail. Basic Test and proxied HTTP
Verify are separate actions; a missing latency value does not mean offline.

See the [guide](docs/guide.md) for shortcuts, preferences, setup, updates,
removal and tests, and [architecture](plans/implementation.md) for ownership.

## Super-strict mode

In network settings, enable **Super-strict mode** and save the settings. This
requires the bundled Arch package and membership in `wheel`. The firewall
covers the whole host, including traffic over network bridges. Enabling it
can interrupt remote access to the computer.

Without a tunnel the network stays blocked across service stops and reboots.
LAN access is closed. App exclusions, country bypass and `direct` rules are
saved and resume when you disable the mode. Block rules remain in force.
The system helper uses encrypted Cloudflare DNS to resolve VPN server names.

## Limits

The separate Linux kill switch and DNS lockdown controls are unavailable. DNS controls describe saved
configuration, not active kernel state. Search covers loaded pages; lists load
100 rows at a time. Backend diagnostic prose can remain in its original language.

Automated checks use inert backend responses and an offscreen host adapter.
They do not certify live shell behavior, VPN traffic routing, leak protection
or full feature parity. See [current status](plans/current-status.md) for open limits.

## Remove

Turn off Super-strict mode and save the settings. Then disconnect the VPN and remove the plugin.

```bash
omarchy plugin remove io.github.pavellizunov.vpnrouter
```

Unloading the plugin detaches its relay. The independent service and saved VPN
data remain; stop the service explicitly as described in the guide.
See [complete removal and backend shutdown](docs/guide.md#removing-the-plugin-and-stopping-the-backend).

## License

[GPL-3.0](LICENSE), preserving [VPNRouter](https://github.com/PavelLizunov/VPNRouter) provenance.
