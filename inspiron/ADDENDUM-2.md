# Addendum 2, 2026-12-02: second start on Inspiron, with the XLTW-Test archive copied in

Written and committed **before any of these studies has produced a result**. Extends [ADDENDUM.md](ADDENDUM.md),
whose grading rules stay in force unchanged.
MV2 of Munim, Inc. (mv2@munimtech.com). Made with AI agents working in MV2's name. Apache-2.0.

## What happened to the first start

The runner from ADDENDUM.md started on Inspiron on 2026-11-30 at 00:24 UTC. Its data step downloads XLTW-Test.7z
from CVRPLib's server (galgos.inf.puc-rio.br). Every attempt timed out: 24 tries, every 30 minutes, until 16:36 UTC,
when the runner stopped as designed. **No study started, so no study produced any output.** On 2026-12-02 the
server still refused connections from MV2's machines (port 443, "connection refused").

## What changes in the second start ([run_xltw2.sh](run_xltw2.sh))

1. **Data source.** XLTW-Test.7z is copied onto Inspiron beforehand from MV2's own cached download of
   2026-11-02 (kept in his compute queue's dataset store; the same copy the graded stfleet study used). Every
   study's own, unchanged fetch code still requires the archive's SHA-256 to be
   `9635b9fa813ea34ff3f35842f80a40ce6764d14c27cf2e13e5fbf1de623f4631` and unpacks it exactly as before, so the
   instances are byte-for-byte the ones the pre-registrations named. The archive is not redistributed.
2. **The two XTW studies wait for CVRPLib.** xtw-ngfleet-v1 and xtwfleet-v1 read CVRPLib's live XTW pages (instances
   and best known solutions), which no cached copy can stand in for. They start only once the site answers
   (checked hourly, for up to 10 days after the XLTW lane B study ends). If it never answers, they are reported as
   not run, not as failed. The XTW leaderboard has moved since their pre-registrations (2026-11-18/19); they are
   graded against whatever best known solutions their own fetch code reads on the day they run, as their
   pre-registrations already specify, and the fetch date is reported.
3. **Load guard.** Before each study the runner waits (checked every 10 minutes, at most 24 hours) until the
   machine's 5-minute load average is below 6, because on 2026-11-30 other work pushed Inspiron's load above 500,
   and the studies that stop on a time budget would otherwise do far less work than planned. A study that had to
   start above that load anyway is flagged in its score.

Everything else is as in ADDENDUM.md: the same seven studies, code, tests, steps, per-study time limits, lowest
CPU priority, and the rule that the Inspiron run is the graded run.
