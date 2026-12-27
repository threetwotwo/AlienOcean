# Godot launcher 0.2.0 (Mac test thread, 28 Nov 2026), sourced by run_perf.sh, bisect_bench.sh and run_benchmark.command.
# Why: a Godot started straight from a script on the Mac is a background app, and macOS leaves its window at 960x540 for
# 10 to 20 s before full screen takes ("TestLevel: full screen did not take"); Gary saw tests open in a small window.
# Launched through LaunchServices (open -W -n -a Godot.app) it is a normal foreground app and opens full screen at once.
# Usage: ao_godot_open LOG [VAR=VALUE ...] -- <godot args>     (paths in the args must be absolute: open starts it in /)
#   GODOT    the Godot binary (…/Godot.app/Contents/MacOS/Godot); the .app around it is what gets opened
#   AO_TIMEOUT  seconds before a hung run is killed (default 900); only a Godot whose args name this run's --path is killed
#   AO_DIRECT_LAUNCH=1, --headless, or not a Mac: runs the binary directly (no window, or no LaunchServices)
# Returns Godot's own result where it can: 0, 124 on timeout, 134 when a new Godot crash report (.ips) appeared.
ao_godot_open() {
  local log=$1; shift
  local envs=() direct=${AO_DIRECT_LAUNCH:-} a
  while [ $# -gt 0 ] && [ "$1" != "--" ]; do envs+=("$1"); shift; done
  [ "${1:-}" = "--" ] && shift
  for a in "$@"; do [ "$a" = "--headless" ] && direct=1; done
  [ "$(uname)" = Darwin ] || direct=1
  case "$GODOT" in *.app/Contents/MacOS/*) ;; *) direct=1 ;; esac
  if [ -n "$direct" ]; then
    env ${envs[@]+"${envs[@]}"} "$GODOT" "$@" > "$log" 2>&1
    return $?
  fi
  local app="${GODOT%/Contents/MacOS/*}" oe=() e path="" i=0 args=("$@")
  for e in ${envs[@]+"${envs[@]}"}; do oe+=(--env "$e"); done
  while [ $i -lt ${#args[@]} ]; do [ "${args[$i]}" = "--path" ] && path="${args[$((i+1))]}"; i=$((i+1)); done
  local dr=~/Library/Logs/DiagnosticReports before after t0 rc=0
  before=$(ls "$dr" 2>/dev/null | grep -c '^Godot')
  # the app's output goes to the temporary folder first: LaunchServices may not open a file under ~/Documents for it (23 Dec, macOS
  # 26: every launch failed with error -10810). When it still will not launch, the binary is started directly.
  local tmp; tmp=$(mktemp -d "${TMPDIR:-/tmp}/ao_godot.XXXXXX"); : > "$tmp/out"; : > "$tmp/err"; : > "$log"
  local op t0=$SECONDS why="" over=0
  if [ -z "${AO_NO_OPEN:-}" ]; then
    open -W -n -a "$app" ${oe[@]+"${oe[@]}"} --stdout "$tmp/out" --stderr "$tmp/err" --args "$@" 2> "$tmp/open" &
    op=$!; sleep 4
    if ! kill -0 $op 2>/dev/null && ! wait $op; then why=$(tail -1 "$tmp/open" | cut -c1-200); fi
    grep -q "LSOpen.*failed" "$tmp/open" && why=$(grep "LSOpen" "$tmp/open" | tail -1 | cut -c1-200)
  else why="AO_NO_OPEN"; fi
  if [ -n "$why" ]; then
    echo "AO_GODOT_OPEN: started directly ($why)"
    export AO_NO_OPEN=1
    env ${envs[@]+"${envs[@]}"} "$GODOT" "$@" > "$tmp/out" 2> "$tmp/err" &
    op=$!
  fi
  while kill -0 $op 2>/dev/null; do
    if [ $((SECONDS - t0)) -ge "${AO_TIMEOUT:-900}" ]; then
      echo "AO_GODOT_OPEN: timeout after ${AO_TIMEOUT:-900} s, killing the run" >> "$tmp/err"
      ps -axo pid=,args= | awk -v p="$path" 'index($0, ".app/Contents/MacOS/Godot ") && index($0, p) {print $1}' | xargs kill 2>/dev/null
      sleep 3; kill $op 2>/dev/null; rc=124; break
    fi
    # once in a while Godot does not end after it has said its last word (cloud, 27 Dec: it hung in closing down with all results written): AO_LAST = that word, half a minute is given, then it is ended
    if [ -n "${AO_LAST:-}" ] && grep -q "^$AO_LAST" "$tmp/out" 2>/dev/null; then
      over=$((${over:-0} + 1))
      if [ $over -ge 15 ]; then
        echo "AO_GODOT_OPEN: done, but it did not close by itself" >> "$tmp/err"
        ps -axo pid=,args= | awk -v p="$path" 'index($0, ".app/Contents/MacOS/Godot ") && index($0, p) {print $1}' | xargs kill -9 2>/dev/null
        sleep 1; kill $op 2>/dev/null; break
      fi
    fi
    sleep 2
  done
  wait $op 2>/dev/null
  cat "$tmp/out" "$tmp/err" > "$log"; rm -f "$tmp"/{out,err,open}; rmdir "$tmp"
  after=$(ls "$dr" 2>/dev/null | grep -c '^Godot')
  [ "$after" -gt "$before" ] && { echo "AO_GODOT_OPEN: new Godot crash report in $dr" >> "$log"; [ $rc = 0 ] && rc=134; }
  return $rc
}

## ao_import PROJECT_DIR LOG: lets Godot read in what is new, again until it ends well. On the Mac an import that meets a changed compute shader (.glsl) can crash: a worker thread touches the editor's shader panel
## (27 Dec 2026, Godot 4.7: 1,779 models and pictures were left out, and the game fell over their absence). Each pass that crashes has finished at least one shader, so the next gets further.
ao_import() {
  local i
  for i in 1 2 3 4 5 6 7 8 9 10; do
    "$GODOT" --headless --path "$1" --import > "$2" 2>&1 && return 0
    echo "   reading in the new files: pass $i broke off, going on"; cp "$2" "$2.$i"
  done
  return 1
}
