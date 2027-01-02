# Panel interaction and layout review

## Intent

Resolve the confusing first run, stale connection claims, clipped identities,
destructive neighbors and form errors in the owner's panel inventory (64-79).
Check normal and short popups, Russian and English, light and dark themes.
Retain existing service policy, permission prompts and routing semantics.
Do not start a helper, touch the owner's shell or publish private captures.

## Cases and recovery

- With no sources offer direct access to either editor. Never connect on entry.
- When transport stops responding retain the last snapshot for recovery, identify
  the uncertainty and do not claim a working tunnel or offer a dead command.
- Make the selected profile, file, server and routing intent unambiguous. Check
  long matching prefixes, switching, confirmation and data changes while pending.
- Put action failures by the input, keep drafts and allow cancellation or retry.
  Do not echo credentials. Verify scroll reachability and keyboard focus.
- Use native offscreen Qt with a mock backend for interactions and measurements.
  Check localization, source contracts and version independence in CI.

## Scope

Panel, bar, native QML controls, display helpers, locales and tests.
The plugin version advances independently. Leave the backend bundle untouched.

## Outcome

### Follow-up scope at 227b27e

The owner selected four corrections from the second review. On 067 the
stalled transport refuses even a snapshot. Replace the second dismissible
warning with local recovery instructions. Explain the risk to live traffic.
Never issue a command or change transport admission from the disclosure.
On 072 the pinned buttons cover settings. Give them a fixed area outside
the scroll viewport. Keep Save and Revert reachable through errors, resize,
language changes, section switches and a pending write. Describe the DNS
setting separately from platform capabilities without asserting live status.

On 071 explain a rejected save under the editor. Only report a specific
line for syntax that the bundled parser demonstrably rejects. Preserve
server authority, drafts, conflicts and import errors. On 077 explain empty,
malformed and long addresses without displaying any part of the submitted
text in feedback. Keep the explicit reveal control and HTTP compatibility.

Exercise the four flows on synthetic fixtures at normal and small sizes in
both languages. Run the existing Node checks and native offscreen Qt checks,
then verify the exact PR head. If needed, revert only these presentation
changes together. No live service action, installation or release.

### Follow-up outcome

The status stays unknown until the controller recovers. The local guide
advises pausing sensitive transfers and keeping the plugin enabled. Opening,
closing and reopening the guide send no requests. The settings buttons now
occupy their own area. The scrolling viewport ends before their top edge.
Profile DNS and platform support for a separate block are described separately.

Rejected rules retain the text. An incomplete line or unknown action gets
its line number only for the same submitted draft. The bundled helper sends
no line number, so other ambiguous errors stay general. The subscription
form distinguishes an empty address, missing scheme, missing host, whitespace
and excessive length. It never echoes the submitted URL in the message.

Verified tree 6f9b3ad47b367bb85b74ae8f18b942c6c03aaffe before recording this
outcome. All 14 Node suites passed with eight tags. mac-worker preflight
found 10 CPUs, load 1.28/1.76/1.91, 59 percent free memory, swap 1132/916
MiB used/free, 214353 MiB of free scratch space, no competing job, Node
24.1.0, macOS SDK 26.5 and .NET 10.0.404. Native isolated Qt passed 74
standard and 20 targeted short-window checks, including overlapping small
cases, plus 18 renders. Inspected both sizes, including the expanded guide,
final settings field, inline rule error and masked URL. The tests caught
a stale translation expectation, a static QML scanner ambiguity and an
invalid JSON separator during iteration. All three are fixed. No live
shell session, VPN operation, installation or new release.

### Earlier pass

- Home offers both setup routes, an existing empty subscription has a route to
  management and a stalled controller cannot claim an active connection. The
  bar advertises only available actions. At normal height each section gets a
  48-unit target. Short panels keep the primary controls in view.
- Readable full names, source-aware actions, local validation and error recovery
  replace hidden or ambiguous controls. Removal, replacement and setting a
  public proxy require a review tied to the same selection and revision.
  Rejection leaves the original data intact. Escape returns to the opener.
- Application selection requires both lists from a current read. A failed
  reload offers retry and keeps the editor draft. Refresh and switching tabs
  preserve rules and settings. Undoing input after an external edit cannot
  silently reapply the previous snapshot. Mutations with reviewed arguments
  retain the revision through dispatch. Routing policy remains in the backend.
- The previous silent path for mixed imports now identifies unsupported input
  lines. Exact partial import counts and rule parse line numbers are unavailable
  from the bundled protocol. Do not infer either from the resulting list.

## Evidence

- Tested the plugin code at b3b9c70fe8b9988155877944a7322c36bcce0736,
  tree b9644aacd1e976ad145db1cff43f97b09f3daaa2 before this outcome.
  All 14 Node suites passed on mac-worker with the eight release tags, Node
  24.1.0, macOS SDK 26.5, .NET 10.0.404. Read-only preflight found 10 CPUs,
  load 1.44/1.99/1.95, 57% memory free, swap 1140/2048 MiB used, 23192 MiB
  free on disk and no competing build jobs. No backend version change.
- Native offscreen Qt, installed host controls, in-memory transport, isolated
  HOME and no network. All 33 interaction groups passed in both languages at
  440 by 764. Ten groups also passed in both languages at 400 by 560. Inspect
  the resulting 86 unique outcomes separately from private render fixtures
  (37 scenarios across three size/language/theme combinations, 111 frames).
  Checked layout, focus, recovery and actionable errors, including the review
  overlay. Corrected stale-read handling, overly short popup targets and a
  keyboard regression found in the constrained cases. Source diff clean.
- No live host, clipboard, device, route, installation or service was exercised.
  DPI scaling outside the fixture and host window-manager focus remain runtime
  checks. Roll back the plugin changes together if the host disagrees. No data
  migration or replacement of the bundled helper is necessary.
