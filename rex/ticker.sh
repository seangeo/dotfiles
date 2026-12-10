#!/usr/bin/env bash
# Show a 3-row activity strip for one Claude pane.
#
# Usage: ticker.sh [BLOCK]
# BLOCK is the Rex block that runs Claude. It defaults to REX_BLOCK.
#
# Row 1: state and counts.
# Row 2: recent files, newest on the right.
# Row 3: the latest tool call.

block="${1:-${REX_BLOCK:-}}"
if [ -z "$block" ]; then
  echo "usage: ticker.sh BLOCK" >&2
  exit 1
fi
log="$HOME/.local/state/rex/activity/${block//:/_}.log"

# Report the program status "idle" with app "claude-code". Rex shows the Claude icon.
printf '\033]7501;state=idle:app=claude-code\033\\'
printf '\033[?25l\033[2J'
trap 'printf "\033[?25h\n"' EXIT

render() {
  # With FRAMES > 0, awk prints one slide animation as FRAMES + 1 frames of 3 lines each.
  # With FRAMES = 0, awk prints one frame at rest.
  awk -F'\t' -v width="$1" -v frames="${3:-0}" -v now="$(date +%s)" '
    function base(p,   n, a) { n = split(p, a, "/"); return a[n] == "" ? p : a[n] }
    function age(s) { return s < 90 ? s "s" : int(s / 60) "m" }
    function clip(s) { return length(s) > width - 2 ? substr(s, 1, width - 3) "…" : s }
    # Return row 2. tt is the slide progress in thousandths:
    # 1000 when the newest file is at the right edge, 0 when it is at rest.
    function row2(tt,   shift, off, maxcol, c, col, line, cur) {
      delete scr; delete ssty
      shift = 0
      if (nc > wd) shift = int((grow < nc - wd ? grow : nc - wd) * tt / 1000 + 0.5)
      off = int((wd - (ns - first_rest + 1)) * tt / 1000 + 0.5)
      if (off < 0) off = 0
      maxcol = 0
      for (c = 1; c <= nc; c++) {
        col = c - first_rest + 1 + (c >= ns ? off : shift)
        if (col < 1 || col > wd) continue
        scr[col] = cell[c]; ssty[col] = sty[c]
        if (col > maxcol) maxcol = col
      }
      line = ""; cur = ""
      for (col = 1; col <= maxcol; col++) {
        if (col in scr) {
          if (ssty[col] != cur) { line = line "\033[0m" ssty[col]; cur = ssty[col] }
          line = line scr[col]
        } else {
          if (cur != "") { line = line "\033[0m"; cur = "" }
          line = line " "
        }
      }
      return line "\033[0m\033[K"
    }
    {
      last_ts = $1; last_kind = $2
      if ($2 == "X") next
      act_kind = $2; act = $3
      if ($2 == "R" || $2 == "E" || $2 == "W") {
        if (!(($2 SUBSEP $3) in seen)) { seen[$2, $3] = 1; total[$2]++ }
        if (!($3 in kind) || $2 != "R") kind[$3] = $2
        ord[NR] = $3; pos[$3] = NR
      }
    }
    END {
      if (NR == 0) { printf "\033[2m○ waiting for events\033[K\033[0m\n\033[K\n\033[K"; exit }
      since = now - last_ts
      if (last_kind == "X")  state = "\033[2m○ idle " age(since) "\033[0m"
      else if (since > 30)   state = "\033[33m◐ quiet " age(since) "\033[0m"
      else                   state = "\033[1;32m● working\033[0m"
      row1 = sprintf("%s  \033[2m%d read · %d edited · %d new\033[0m\033[K", \
        state, total["R"], total["E"], total["W"])

      color["R"] = "\033[2m"; color["E"] = "\033[33m"; color["W"] = "\033[32m"
      n = 0
      for (i = NR; i >= 1 && n < 40; i--) {
        if (!(i in ord) || pos[ord[i]] != i) continue
        n++
        nm[n] = kind[ord[i]] " " base(ord[i]); st[n] = color[kind[ord[i]]]
      }
      # Lay the files out as one cell per screen column, oldest first.
      nc = 0
      for (j = n; j >= 1; j--) {
        if (j < n) {
          cell[++nc] = " "; sty[nc] = "\033[2m"
          cell[++nc] = "·"; sty[nc] = "\033[2m"
          cell[++nc] = " "; sty[nc] = "\033[2m"
        }
        style = (j == 1 ? "\033[1m" : "") st[j]
        for (k = 1; k <= length(nm[j]); k++) { cell[++nc] = substr(nm[j], k, 1); sty[nc] = style }
      }
      # Set the layout values that row2 uses.
      wd = width - 1
      grow = (n > 1) ? length(nm[1]) + 3 : length(nm[1])
      first_rest = (nc > wd) ? nc - wd + 1 : 1
      ns = nc - grow + 1

      verb["R"] = "Read "; verb["E"] = "Edit "; verb["W"] = "Write "
      verb["S"] = "Search "; verb["B"] = "$ "; verb["O"] = "Tool "
      row3 = sprintf("\033[2m%s\033[0m\033[K", clip(verb[act_kind] act))

      if (frames > 0) {
        # Ease out: the file moves fast at first and slows near its spot.
        for (f = 0; f <= frames; f++) {
          left = frames - f
          print row1
          print row2(int(left * left * 1000 / (frames * frames)))
          print row3
        }
      } else {
        print row1
        print row2(0)
        printf "%s", row3
      }
    }
  ' "$2"
}

# Slide animation: FRAMES frames, DELAY seconds of sleep after each frame.
# awk prints all the frames at once, so a frame costs only the sleep.
FRAMES=60
DELAY=0.016

# Clear the strip when a commit happens in the Claude pane's repository.
# The log stays. The strip ignores events with a time at or before reset_ts.
# A change of HEAD clears the strip only when the newest reflog entry is a commit.
# A checkout, a pull or a switch of repository does not clear it.
reset_ts=0
head_dir=""
head_seen=""
check_commit() {
  local dir head
  dir=$(rex block call -b "$block" process 2>/dev/null | jq -r '.foreground.cwd // empty')
  [ -n "$dir" ] || return 0
  head=$(git -C "$dir" rev-parse HEAD 2>/dev/null) || return 0
  if [ "$dir" = "$head_dir" ] && [ -n "$head_seen" ] && [ "$head" != "$head_seen" ]; then
    case $(git -C "$dir" reflog -1 --format=%gs HEAD 2>/dev/null) in
      commit*) reset_ts=$(date +%s) ;;
    esac
  fi
  head_dir=$dir
  head_seen=$head
}

sig_prev=""
first=1
tick=0
while true; do
  # Check for a commit once every 5 ticks, about once a second.
  if ((tick % 5 == 0)); then check_commit; fi
  tick=$((tick + 1))
  # tput cols reports 80 here because stdout is not a terminal. stty reads the real size.
  size=$(stty size </dev/tty 2>/dev/null)
  cols=${size##* }
  [[ "$cols" =~ ^[0-9]+$ ]] || cols=80
  if [ -f "$log" ]; then
    tail -n 1000 "$log" 2>/dev/null | awk -F'\t' -v c="$reset_ts" '$1 > c' >"$log.view"
    # The last read, edit or write event. A change means a file moved to the right end.
    sig=$(grep -E $'\t[REW]\t' "$log.view" | tail -n 1)
    if [ "$first" = 0 ] && [ -n "$sig" ] && [ "$sig" != "$sig_prev" ]; then
      render "$cols" "$log.view" "$FRAMES" |
        while IFS= read -r r1 && IFS= read -r r2 && IFS= read -r r3; do
          printf '\033[H%s\n%s\n%s' "$r1" "$r2" "$r3"
          sleep "$DELAY"
        done
    fi
    sig_prev="$sig"
    printf '\033[H'
    render "$cols" "$log.view" 0
  else
    printf '\033[H\033[2m○ waiting for events\033[K\033[0m\n\033[K\n\033[K'
  fi
  first=0
  sleep 0.2
done
