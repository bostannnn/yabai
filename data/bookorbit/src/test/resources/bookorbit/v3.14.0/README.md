# BookOrbit response shapes, v3.14.0

Recorded on 29 December 2026 from a real BookOrbit 3.14.0 with `X-Api-Key` sign-in, then scrubbed: every title, name,
description, path, note and identifier is a placeholder, every date is moved by a fixed amount, long lists are cut to
three entries. Field names, types, nulls and enum values are as the server sent them. `error-*.json` are the bodies
of a 404, a 403 (missing permission) and a 400 (validation).

Requests behind each file are listed in `docs/plans/BOOKORBIT_PLAN.md`, "What was tried on the owner's server".

`annotations.json`, `bookmarks.json`, `reading-attempts.json`, `reading-progress-write.json` and `status-write.json`
were written by hand from the answers the same server gave to the test writes of that day (the plan lists them); the
server had nothing of the kind stored to record. Note that the book detail gives a status's dates as full timestamps
while the status write answers with days.
