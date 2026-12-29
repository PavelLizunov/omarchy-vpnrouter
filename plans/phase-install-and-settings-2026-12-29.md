# Backend installation and settings consistency

Base d774a4f1065ac6ac71507fca2a3d8ac881afee75. Scope is limited to the two
existing desktop reports. No service activation, live network changes,
publication or advisory updates.

## Expected behaviour

- Only an authenticated package in administrator-controlled storage may
  reach a privileged installation. Do not give a package manager a pathname
  from the plugin. Keep the explicit click and handle cancellation.
- The coordinated Arch package controls access to the network runtime.
  A private controller socket is an additional boundary.
- Settings must wait for a complete read from the current backend. Unrelated
  edits preserve strict DNS, stale queued writes are discarded and success
  requires a readback. A deliberate toggle must still work.

## Verification and recovery

Use private synthetic files, inert package-manager doubles, protocol fixtures
and offscreen QML. Do not touch current installations. Report any missing
distribution prerequisites. Withdraw the new candidate if these checks fail.
Keep the previous profile and do not restore an unsafe installation path.

## Source comparison and staged outcome

The latest release v2.51.0 (ab27f6c, Headless a97808f), prerelease v2.52.0
(5bd01ca, Headless 4c641c6) and main d774a4f (Headless d0d8869) still used
the plugin-local digest and path. Their settings code could also resubmit
a default Strict DNS value. The coordinated system package still made the
network runtime executable by all users. Super-strict mode and the private
service socket did not change these installation and settings contracts.

In candidate 2.53.0-r2 the desktop passes an already open input to the
system verifier. The existing bundle is marked blocked-legacy and is
ineligible for installation. A tag check requires the replacement package.
The import tool checks the successful main-branch Arch run, package identity,
source commit, build manifest, digest and restricted policy before replacing
the previous bundle. This import does not authorize a system installation.

The settings page waits for the service response with a boolean strictDns.
It omits untouched Strict DNS, pins queued writes to the loaded revision and
checks the returned DNS choice on readback. A failed or stale read is retryable.

Local offline fixtures passed in both languages. All 74 offscreen interaction
cases, 14 JavaScript suites, 42 packaging tests and eight installation and
bundle tests passed. The tag check rejected the legacy bundle as intended.
An isolated cross-project run exercised the actual desktop and verifier
scripts twice with a synthetic archive, process doubles and no host privileges.
A short recovery message initially no longer opened its details automatically.
Keeping the two-line guidance restored the compact-layout check.

Integration remains pending. Build the matching restricted Headless package
in its approved Arch workflow, import the exact successful main artifact and
recheck installation, reinstallation, cancellation and saved settings on an
isolated test machine. Do not publish or install this intermediate tree.

Independent source review matched both requirements. The coordinated local
Headless change is bda3129a3ae2fbc5044e9261c1356fea70805b37. It has no
published package yet.

## GitHub delivery

The follow-up request covers the Omarchy plugin and a matching Arch package.
Prepare 2.53.0-r3 as a prerelease. Keep the private r2 package out of the
release history and retain the 60-second manual server selection timeout.
The release tag must reject local packages. Import only a successful Arch
artifact from the merged VPNRouter main revision, record its provenance and
verify the package identity before publication. Keep the current stable
release in place. If packaging or checks fail, withhold the new tag and
leave installed systems untouched.

## Public package

[VPNRouter #891](https://github.com/PavelLizunov/VPNRouter/pull/891)
passed all 16 checks. The merged source tree matches the tested revision.
[Main build 52527644873](https://github.com/PavelLizunov/VPNRouter/actions/runs/52527644873)
produced the x86_64 package `0.1.0.r241.gd0fc1c4-1`. Its build, offline
installation check and reinstallation through the system verifier passed.
The import checked the archive digest, package metadata, restricted policy,
source revision and manifest against the main artifact. The system verifier
and install hook matched the merged sources byte for byte.

The plugin release uses the official build only. The earlier internal
installation is separate evidence. This publication does not upgrade
running systems or claim a live network test of the release archive.
