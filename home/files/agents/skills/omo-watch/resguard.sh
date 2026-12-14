#!/bin/bash
# Resource guard for the omo-watch skill: memory/tmpfs/disk pressure watch
# plus stale /tmp cleanup. Start it as its own omp service next to watch.py.
# Scope: /tmp scratch only. Never touches $R/tmp (live omo run roots), other
# projects, or anything without an age floor and a no-reference check.
R=${OMO_WATCH_RUNTIME:-${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/omo-watch}
LOG=$R/resguard.log
tick=0
mem_state=ok; disk_state=ok
log() { echo "$(date +%F' '%T) $*" >>"$LOG"; }
emit() { echo "$*"; log "$*"; }
echo "resguard start"

clean_tmp() {
  local freed=0 now d b floor age ref c sz p
  now=$(date +%s)
  log "cleanup start"
  for d in /tmp/*; do
    [ -d "$d" ] && [ ! -L "$d" ] || continue
    b=${d##*/}
    case "$b" in
      .*|systemd*|tmp.*|node-compile-cache|bun-*|hsperfdata*|playwright*|vscode*|\
      snap*|android*|tmux*|ssh-*|pulse-*|runtime-*|proc-macro*|go-build*|\
      rustdoctest*|cargo-*|fontconfig*|mise*|X11*|ICE*|dbus*|keyring*|kde*|\
      wayland*|luacov*|jiti*|omp-*) continue ;;
    esac
    floor=3600
    case "$b" in *exp*|*chaos*|*evidence*|*probe*) floor=43200 ;; esac
    age=$(( now - $(stat -c %Y "$d") ))
    [ "$age" -ge "$floor" ] || continue
    ref=0
    for p in /proc/[0-9]*; do
      c=$(readlink "$p/cwd" 2>/dev/null) || continue
      case "$c" in "$d"|"$d"/*) ref=1; break ;; esac
    done
    [ "$ref" = 1 ] && continue
    fuser -s "$d" 2>/dev/null && continue
    sz=$(du -sk "$d" 2>/dev/null | cut -f1)
    [ "${sz:-0}" -ge 1024 ] || continue
    rm -rf -- "$d" && { freed=$((freed + sz)); log "rm $d (${sz}K)"; }
  done
  # leaked Chrome/Bun browser profiles (normally removed on clean exit;
  # crashed tool runs leave ~150M each). Live profiles are skipped by fuser.
  for d in /tmp/.*-00000000.bun-chrome /tmp/.org.chromium.* /tmp/.com.google.Chrome.*; do
    [ -d "$d" ] || continue
    age=$(( now - $(stat -c %Y "$d") ))
    [ "$age" -ge 900 ] || continue
    fuser -s "$d" 2>/dev/null && continue
    sz=$(du -sk "$d" 2>/dev/null | cut -f1)
    rm -rf -- "$d" && { freed=$((freed + ${sz:-0})); log "rm $d (${sz:-0}K)"; }
  done
  for f in /tmp/omp-sshots-* /tmp/tmp.?????????? /tmp/omowright-*; do
    [ -e "$f" ] || continue
    age=$(( now - $(stat -c %Y "$f") ))
    [ "$age" -ge 3600 ] || continue
    fuser -s "$f" 2>/dev/null && continue
    sz=$(du -sk "$f" 2>/dev/null | cut -f1)
    rm -rf -- "$f" && { freed=$((freed + ${sz:-0})); log "rm $f (${sz:-0}K)"; }
  done
  log "cleanup done freed=${freed}K"
  if [ "$freed" -ge 307200 ]; then
    emit "CLEAN reclaimed $((freed / 1024))M /tmp"
  fi
  # log rotation
  for l in "$R/watch.log" "$LOG" "$R/clean.log"; do
    [ -f "$l" ] || continue
    lim=1048576; [ "$(basename "$l")" = watch.log ] && lim=5242880
    if [ "$(stat -c %s "$l")" -gt "$lim" ]; then
      tail -n 2000 "$l" >"$l.tmp" && mv "$l.tmp" "$l"
    fi
  done
}

while :; do
  # --- memory pressure ---
  read -r avail_mb swap_pct psi < <(awk '
    /^MemAvailable:/ { a=$2 }
    /^SwapTotal:/ { t=$2 } /^SwapFree:/ { f=$2 }
    END { printf "%d %d", a/1024, (t ? int(100*(t-f)/t) : 0) }' /proc/meminfo; echo "")
  psi=$(awk '/^some/{print $2}' /proc/pressure/memory 2>/dev/null | cut -d= -f2)
  if [ "${avail_mb:-9999}" -lt 1500 ] || [ "${swap_pct:-0}" -ge 85 ]; then s=crit
  elif [ "${avail_mb:-9999}" -lt 3000 ] || [ "${swap_pct:-0}" -ge 70 ]; then s=warn
  else s=ok; fi
  if [ "$s" != "$mem_state" ]; then
    if [ "$s" = ok ]; then
      emit "MEM ok avail=${avail_mb}M swap=${swap_pct}%"
    else
      top=$(ps -eo rss=,comm= --sort=-rss | head -3 | awk '{printf "%dM:%s ", $1/1024, $2}')
      emit "ALERT MEM $s avail=${avail_mb}M swap=${swap_pct}% psi=${psi:-?} top=${top}"
    fi
    mem_state=$s
  fi
  # --- OOM kills (systemd scope failures name oom-kill) ---
  oomline=$(journalctl --since '-10 min' -q --no-pager 2>/dev/null | rg -i 'oom-kill|Out of memory|Killed process' | tail -1)
  if [ -n "$oomline" ] && [ "$oomline" != "$(cat "$R/resguard.oom" 2>/dev/null)" ]; then
    printf '%s' "$oomline" >"$R/resguard.oom"
    emit "ALERT OOM ${oomline:0:220}"
  fi
  # --- disk pressure (tmpfs counts as RAM: absolute caps too) ---
  ds=ok
  for fs in / /tmp /run/user/1000; do
    pct=$(df --output=pcent "$fs" 2>/dev/null | tail -1 | tr -dc '0-9')
    if [ "${pct:-0}" -ge 90 ]; then ds=crit
    elif [ "${pct:-0}" -ge 85 ] && [ "$ds" = ok ]; then ds=warn; fi
  done
  tmp_mb=$(df -m /tmp 2>/dev/null | tail -1 | awk '{print $3}')
  run_mb=$(df -m "/run/user/$(id -u)" 2>/dev/null | tail -1 | awk '{print $3}')
  if [ "${tmp_mb:-0}" -ge 10240 ] || [ "${run_mb:-0}" -ge 2800 ]; then ds=crit
  elif { [ "${tmp_mb:-0}" -ge 6144 ] || [ "${run_mb:-0}" -ge 2000 ]; } && [ "$ds" = ok ]; then ds=warn; fi
  if [ "$ds" != "$disk_state" ]; then
    if [ "$ds" = ok ]; then
      emit "DISK ok"
    else
      emit "ALERT DISK $ds $(df -h / /tmp "/run/user/$(id -u)" | tail -3 | awk '{printf "%s=%s ", $6, $5}')"
    fi
    disk_state=$ds
  fi
  # --- cleanup every 6 min, and once at start ---
  if [ $((tick % 3)) -eq 0 ]; then clean_tmp; fi
  tick=$((tick + 1))
  sleep 120
done
