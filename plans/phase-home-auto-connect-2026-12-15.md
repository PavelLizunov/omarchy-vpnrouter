# Connect through a verified subscription server on Home

The installed 2.51.4-r2 panel selected a row only on Servers. Home offered
Connect even while the daemon reported a lost connection with a live tunnel.
The engine endpoint and the saved row could differ.

Bring the installed selection UI forward with the published super-strict UI,
use the coordinated Headless capability on Home, keep manual Connect and
Disconnect, and show progress and actionable failures in English and Russian.
Keep a single cancellable operation in the service so reopening the panel or
clicking twice cannot launch a second connection. Preserve settings, feeds,
application filters and the current route if no server passes verification.

Test the actual service functions, queue and error states, render the narrow
and regular QML controls in both languages on the Omarchy worker and check
the installed plugin and actual tunnel separately. Compare actual selected
row, transport and indicator without retaining subscription data. Restore
the previous plugin and package if deployment fails. No public tag or
mobile build is part of this change.

## Outcome

Reproduced an error indicator and Connect action despite active traffic.
Three direct service snapshots reported connection_lost. Reattaching the
client did not fix the status. The daemon and tunnel stayed up throughout.
