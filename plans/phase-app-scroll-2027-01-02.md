# Application list scrolling on Omarchy

## Intent

The owner reported that the application picker jumps upward while browsing
for an exclusion. The installed UI matches v2.54.1. PR #17 also changes
list loading and focus behavior. Check both versions with the same inputs.
Keep manual names, application identity, selection and route policy intact.

## Reproduction

With 60 apps, 70 background processes and 12 exclusions, focus the manual
entry and scroll away. A single status poll moved the viewport from 1900
to 218 on v2.54.1 and to 191 on 4a67abd. The same poll pulled the viewport
down toward an offscreen Add button. After Add on 4a67abd, a delayed
apps.list reply shrank the scrollable area from 7824 to 199 and reset
the offset from 2345 to zero. On v2.54.1 the row moved down by 46 instead.

## Approach and risks

Use the offscreen panel, real Qt wheel events, the existing test transport
and synthetic lists. Trace the viewport, focused item and position of the
visible application through idle polling, window metadata churn, changing
lists, filtering, adding an exclusion and delayed or failed responses.
Check for the same scroll loss in related interactions. Do not let a stale
list authorize a write. Keyboard navigation must still reveal its target.
Avoid a live shell restart and changes to VPN or routing state.

## Verification and rollback

1. Check the complete plugin against the hosted packaging and UI contracts.
2. Add focused, failing interaction coverage and verify the corrected paths.
3. Record the cause, tested revisions, outcomes and remaining limitations.
4. Inspect reentrancy, stale selection, data handling and missed coverage.
5. Compare normal and constrained native Qt panels in both locales.
6. No storage migration or helper change. Revert the affected view and tests
   together if scrolling or selection regresses.

## Outcome

- A read-only status poll deactivated the focused input or button. Restoring
  focus ran the normal keyboard reveal path, undoing wheel input. A standalone
  poll now leaves the controls enabled. A queued action immediately locks
  further edits. The queue still pins a replacement to the reviewed revision.
  Server probes, free servers and pagination used the same faulty condition.
- A write may announce the new revision before its acknowledgement. Keep
  the disabled picker visible during that write and its one matching readback.
  A different profile, failed read or unavailable snapshot cannot use that
  exception to authorize an edit. Retry reads the saved list without sending
  the change again.
- Ignore nonvisual window metadata in row delegates. When the saved list
  grows above the viewport, compensate for the change in the picker header's
  position using the current scroll offset. Tab navigation still reveals
  its target. A real group change still promotes or demotes a process.

### Verification

Tested tree `560d547de8567c46220bd82a25113c5fe34ed6a1` before this outcome
entry. The new Qt checks failed before the fixes. In one run, 54 wheel events
over two real panel timer ticks on a 185-row Russian picker produced a maximum
backward jump of 1416 logical pixels on v2.54.1. The corrected picker moved
3356 pixels forward with zero backward movement. The English run had less
than one pixel of reverse movement during wheel settling.

- 28 native Qt checks passed at 440 x 764, plus four at 400 x 560 at 2x.
  Cases cover keyboard and wheel focus, a held poll, duplicate clicks,
  early revision events, post-save scrolling, a stale write, readback
  failure, retry, related list controls and existing form/queue behavior.
- In 16 additional 1x captures over both sizes and languages, the two-tick
  frames matched the initial frames pixel for pixel. After saving, only
  the chosen row's action changed. Its top stayed at y=130 relative to the
  viewport. A separate edge test kept all 24 selected rows in place across
  both routing lists, including a first addition at the bottom.
- All 14 Node suites passed against eight tags on mac-worker. Preflight
  reported 10 CPUs, load 1.22/1.32/1.31, 60 percent memory free, 1116/932
  MiB swap used/free, 214339 MiB free on the job volume, no competing job,
  Node 24.1.0, macOS SDK 26.5 and .NET 10.0.404.

The native checks used the installed Qt and shell controls with an offscreen
window adapter, an in-memory helper and synthetic process/window data.
They did not exercise a live compositor, a real VPN or a route change.
See [PR #17](https://github.com/PavelLizunov/omarchy-vpnrouter/pull/17)
for the hosted package and contract checks on the submitted commit.
