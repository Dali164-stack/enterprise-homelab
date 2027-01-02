# Service and change workflow

Use GitHub Issues as the service desk and pull requests as the change record.

1. Record an incident, service request, or change with the matching issue form.
2. The sysadmin lead assigns an owner and impact/severity, links affected services, and records evidence without secrets.
3. Changes to tracked configuration use a branch and pull request. Include a backup/restore point, validation steps, and a rollback command or procedure.
4. Before a live change, confirm a recent successful backup and note the maintenance window. For network, firewall, identity, or storage changes, keep console access and a known-good config export.
5. Apply one change at a time. Check the daily report and service endpoints; document the result in the issue.
6. If validation fails, roll back first, restore service, then investigate in a separate change.
7. Close the issue only after the service owner confirms the outcome and any migration notes are recorded.

Database/schema migrations require a tested backup and a forward/rollback plan. Never use a production database as the test target. Keep source and destination versions and the restore result in the ticket.

Routine package updates are batched into a planned maintenance window. Security-critical updates get a separate risk review and a fresh backup. The automation in `ops/windows/` is read-only except for starting VMs and copying encrypted backup archives.
