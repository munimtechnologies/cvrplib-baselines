#!/usr/bin/env bash
# Runs MV2's seven queued routing studies (cvrplib-baselines) on Inspiron, unchanged, outside the compete lane.
# Each study's own setup and run steps are copied verbatim from its compete job.json; only /data and /out are
# replaced by $DATA and $OUT. Two lanes run side by side (each study is single-threaded).
# MV2 of Munim, Inc. (mv2@munimtech.com). Made with AI agents working in MV2's name. Apache-2.0.
# Start with:  systemd-run --user --unit=mv2-xltw -p CPUWeight=1 -p MemoryMax=6G bash ~/mv2-xltw/run_xltw.sh
set -u
ROOT="$HOME/mv2-xltw"
export DATA="$ROOT/data"
RES="$ROOT/results"
mkdir -p "$DATA" "$RES"
export PATH="$ROOT/venv/bin:$PATH"
log() { echo "$(date -u +%FT%TZ) $*" >> "$RES/runner.log"; }
log "runner started on $(hostname), $(nproc) threads, $(python -V 2>&1)"

run_job() {  # name timeout_minutes script
  local name="$1" tmin="$2" script="$3"
  local dir="$ROOT/jobs/$name" res="$RES/$name"
  if [ -f "$res/status.json" ]; then log "skip $name (already has status.json)"; return; fi
  mkdir -p "$res/out"
  local start rc=0
  start="$(date -u +%FT%TZ)"
  log "start $name"
  ( cd "$dir" && OUT="$res/out" timeout "${tmin}m" bash -ec "$script" ) >"$res/stdout.txt" 2>"$res/stderr.txt" || rc=$?
  printf '{"name": "%s", "host": "inspiron", "start": "%s", "end": "%s", "exit_code": %d, "python": "%s"}\n' \
    "$name" "$start" "$(date -u +%FT%TZ)" "$rc" "$(python -V 2>&1)" > "$res/status.json"
  log "end $name exit $rc"
}

# 0. XLTW-Test instances once (bsfleet's own fetch.py: download, sha256 check, extract). The CVRPLib host is
#    sometimes unreachable, so retry every 30 min for up to 12 h.
ok=0
for i in $(seq 1 24); do
  if ( cd "$ROOT/jobs/xltw-bsfleet-v1" && python fetch.py "$DATA" ) >>"$RES/prep.log" 2>&1; then ok=1; break; fi
  log "data prep try $i failed; sleeping 30 min"
  sleep 1800
done
if [ "$ok" != 1 ]; then log "data prep failed 24 times; stopping"; exit 1; fi
log "data ready"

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
}

laneA &
laneB &
wait
log "all done"
touch "$RES/ALL-DONE"
