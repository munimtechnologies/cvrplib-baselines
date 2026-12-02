#!/usr/bin/env bash
# Second start of MV2's queued routing studies (cvrplib-baselines) on Inspiron. See inspiron/ADDENDUM-2.md.
# Same seven studies, same setup and run steps, same time limits as run_xltw.sh (2026-11-29). Changes:
#  1. The first start never ran a study: CVRPLib's download host timed out 24 times in 16 h (2026-11-30). The
#     XLTW-Test archive is now copied in beforehand from MV2's own cached download (the 2026-11-02 copy his stfleet
#     study used). Each study's own fetch code still checks its sha256 (9635b9fa...4631) and unpacks it as before.
#  2. The two XTW studies (ngfleet, xtwfleet) read CVRPLib's live web pages, so they start only once that site
#     answers (checked hourly for up to 10 days); otherwise they are logged as not started.
#  3. Before each study, wait (up to 24 h, checked every 10 min) until the 5-minute load average is below 6, so the
#     time-budgeted studies are not starved by other work on the machine. The wait is logged.
# MV2 of Munim, Inc. (mv2@munimtech.com). Made with AI agents working in MV2's name. Apache-2.0.
# Start with:  systemd-run --user --unit=mv2-xltw2 -p CPUWeight=1 -p MemoryMax=6G bash ~/mv2-xltw/run_xltw2.sh
set -u
ROOT="$HOME/mv2-xltw"
export DATA="$ROOT/data"
RES="$ROOT/results"
mkdir -p "$DATA" "$RES"
export PATH="$ROOT/venv/bin:$PATH"
SITE="https://galgos.inf.puc-rio.br/cvrplib/index.php/en/"
log() { echo "$(date -u +%FT%TZ) $*" >> "$RES/runner.log"; }
log "runner v2 started on $(hostname), $(nproc) threads, $(python -V 2>&1), load $(cut -d' ' -f1-3 /proc/loadavg)"

wait_quiet() {  # name
  local i
  for i in $(seq 1 144); do
    if awk '{exit !($2 < 6)}' /proc/loadavg; then
      [ "$i" -gt 1 ] && log "$1: load fell to $(cut -d' ' -f2 /proc/loadavg) after $(( (i - 1) * 10 )) min"
      return 0
    fi
    [ "$i" -eq 1 ] && log "$1: waiting for 5-min load < 6 (now $(cut -d' ' -f2 /proc/loadavg))"
    sleep 600
  done
  log "$1: load still $(cut -d' ' -f2 /proc/loadavg) after 24 h; starting anyway (flag in the score)"
}

run_job() {  # name timeout_minutes script
  local name="$1" tmin="$2" script="$3"
  local dir="$ROOT/jobs/$name" res="$RES/$name"
  if [ -f "$res/status.json" ]; then log "skip $name (already has status.json)"; return; fi
  wait_quiet "$name"
  mkdir -p "$res/out"
  local start rc=0
  start="$(date -u +%FT%TZ)"
  log "start $name (load $(cut -d' ' -f1-3 /proc/loadavg))"
  ( cd "$dir" && OUT="$res/out" timeout "${tmin}m" bash -ec "$script" ) >"$res/stdout.txt" 2>"$res/stderr.txt" || rc=$?
  printf '{"name": "%s", "host": "inspiron", "runner": "v2", "start": "%s", "end": "%s", "exit_code": %d, "python": "%s", "load_end": "%s"}\n' \
    "$name" "$start" "$(date -u +%FT%TZ)" "$rc" "$(python -V 2>&1)" "$(cut -d' ' -f1-3 /proc/loadavg)" > "$res/status.json"
  log "end $name exit $rc"
}

site_up() {
  python - "$SITE" >/dev/null 2>&1 <<'EOF'
import sys, urllib.request
req = urllib.request.Request(sys.argv[1], headers={"User-Agent": "MV2 of Munim, Inc. (mv2@munimtech.com)"})
urllib.request.urlopen(req, timeout=60).read(1)
EOF
}

wait_site() {
  local i
  for i in $(seq 1 240); do
    if site_up; then log "CVRPLib site answers"; return 0; fi
    if [ $(( (i - 1) % 24 )) -eq 0 ]; then log "CVRPLib site unreachable (check $i of 240, hourly)"; fi
    sleep 3600
  done
  return 1
}

# 0. XLTW-Test: the archive should already be at $DATA/xltw-test/XLTW-Test.7z. bsfleet's own fetch.py checks its
#    sha256 and unpacks it (it downloads only if the archive is missing).
ok=0
for i in $(seq 1 6); do
  if ( cd "$ROOT/jobs/xltw-bsfleet-v1" && python fetch.py "$DATA" ) >>"$RES/prep.log" 2>&1; then ok=1; break; fi
  log "data prep v2 try $i failed; sleeping 30 min"
  sleep 1800
done
if [ "$ok" != 1 ]; then log "data prep v2 failed 6 times; stopping"; exit 1; fi
log "data ready ($(find "$DATA/xltw-test" -name '*.vrp' | wc -l) instance files)"

laneA() {
  run_job xltw-stcheck-v1 240 '
sh -c "python -m unittest -v test_stcheck || echo STCHECK-TESTS-FAILED"
python stcheck.py --data-dir "$DATA" --out-dir "$OUT"'
  run_job xltw-bsfleet-v1 360 '
python fetch.py "$DATA"
sh -c "timeout 1800 python -m unittest -v test_bsfleet || echo BSFLEET-TESTS-FAILED"
python bsfleet.py --data-dir "$DATA" --out-dir "$OUT"'
  run_job xltw-cgfleet-v1 240 '
python fetch.py "$DATA"
sh -c "python -m unittest -v test_cgfleet || echo CGFLEET-TESTS-FAILED"
python cgfleet.py --data-dir "$DATA" --out-dir "$OUT"'
  run_job xltwdet2-v1 220 '
python getdet2.py
python fetch_helpers.py "$DATA"
python lock.py --resolve --fetch
bash build.sh --offline
sh -c "python -m unittest -v test_pkg || echo XLTWDET2-PKG-TESTS-FAILED"
sh -c "python -m unittest -v test_budget || echo XLTWDET2-BUDGET-TESTS-FAILED"
sh -c "python -m unittest -v test_det2run || echo XLTWDET2-SCORER-TESTS-FAILED"
python det2run.py --data-dir "$DATA" --out-dir "$OUT"'
}

laneB() {
  run_job xltw-tmatch-v1 180 '
python fetch.py "$DATA"
sh -c "python -m unittest -v test_tmatch || echo TMATCH-TESTS-FAILED"
python tmatch.py --data-dir "$DATA" --out-dir "$OUT"'
  if wait_site; then
    run_job xtw-ngfleet-v1 300 '
python fetch.py "$DATA"
sh -c "timeout 2400 python -m unittest -v test_ngfleet || echo NGFLEET-TESTS-FAILED"
python xtwprobe.py --out-dir "$OUT"'
    run_job xtwfleet-v1 420 '
python fetch.py "$DATA"
sh -c "timeout 3600 python -m unittest -v test_stfleet || echo STFLEET-TESTS-FAILED"
sh -c "timeout 3600 python -m unittest -v test_cgfleet || echo CGFLEET-TESTS-FAILED"
sh -c "timeout 1800 python -m unittest -v test_xtwfleet || echo XTWFLEET-TESTS-FAILED"
python xtwfleet.py --out-dir "$OUT"'
  else
    log "CVRPLib site unreachable for 10 days: xtw-ngfleet-v1 and xtwfleet-v1 not started"
  fi
}

laneA &
laneB &
wait
log "all done (runner v2)"
touch "$RES/ALL-DONE"
