#!/bin/bash
# Claude Code status line
#
# Layout:
#   left (fixed):    cwd (blue, matches Claude Code's dark-ansi frame chrome) +
#                    git branch, colored green (clean) or yellow (dirty, with
#                    a trailing *)
#   right (aligned): model (+ effort) | context-usage bar | session $ + 5h
#                    rate-limit usage - pushed flush to the right edge
#
# NOTE on terminal width: Claude Code captures this script's stdout rather
# than connecting it to the terminal, so `tput cols` can't see the real
# size - it sets COLUMNS/LINES env vars instead (see statusline docs).
#
# NOTE on "$ usage": Claude Code's status line JSON only exposes
# `cost.total_cost_usd`, which is scoped to the current session - there is
# no true "daily total across sessions" field in the schema. This is shown
# as the closest available proxy. On a Max/Pro subscription (vs. API
# billing) this may render as $0.00 since there's no metered dollar cost
# under the hood - in that case the 5h rate-limit percentage (also shown)
# is the more meaningful signal.

input=$(cat)

# Save the input for rex-sidecar and rex-crab-pond
sid=$(printf '%s' "$input" | jq -r '.session_id // empty')
[ -n "$sid" ] && mkdir -p ~/.claude/state/statusline && printf '%s' "$input" > ~/.claude/state/statusline/"$sid".json

cwd=$(printf '%s' "$input" | jq -r '.workspace.current_dir // empty')
model=$(printf '%s' "$input" | jq -r '.model.display_name // empty')
effort=$(printf '%s' "$input" | jq -r '.effort.level // empty')
used_pct=$(printf '%s' "$input" | jq -r '.context_window.used_percentage // empty')
five_hour=$(printf '%s' "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
cost_usd=$(printf '%s' "$input" | jq -r '.cost.total_cost_usd // empty')

[ -z "$cwd" ] && cwd="$PWD"

# Shorten $HOME to ~
pwd_display=${cwd/#$HOME/\~}

# --- Left: cwd (blue) + git branch (green/yellow, * if dirty) ---
branch=""
git_state=""
if git -C "$cwd" --no-optional-locks rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  branch=$(git -C "$cwd" --no-optional-locks branch --show-current 2>/dev/null)
  if [ -n "$(git -C "$cwd" --no-optional-locks status --porcelain 2>/dev/null)" ]; then
    git_state="dirty"
  else
    git_state="clean"
  fi
fi

pwd_seg=$(printf "\033[34m%s\033[0m" "$pwd_display")

if [ -n "$branch" ]; then
  if [ "$git_state" = "dirty" ]; then
    branch_seg=$(printf "\033[33m%s*\033[0m" "$branch")
  else
    branch_seg=$(printf "\033[32m%s\033[0m" "$branch")
  fi
  left="$pwd_seg ($branch_seg)"
else
  left="$pwd_seg"
fi

# --- model + reasoning effort ---
if [ -n "$effort" ] && [ "$effort" != "null" ]; then
  middle=$(printf "\033[2m%s (effort: %s)\033[0m" "$model" "$effort")
else
  middle=$(printf "\033[2m%s\033[0m" "$model")
fi

# --- context usage progress bar, color-coded by fullness ---
bar=""
if [ -n "$used_pct" ] && [ "$used_pct" != "null" ]; then
  pct=$(printf "%.0f" "$used_pct")
  width=20
  filled=$(( pct * width / 100 ))

  [ "$filled" -gt "$width" ] && filled=$width
  [ "$filled" -lt 0 ] && filled=0
  empty=$(( width - filled ))
  if [ "$pct" -lt 50 ]; then
    color="32"
  elif [ "$pct" -lt 80 ]; then
    color="33"
  else
    color="31"
  fi
  filled_str=$(printf "%${filled}s" "")
  filled_str=$(printf '%s' "$filled_str" | tr ' ' '#')
  empty_str=$(printf "%${empty}s" "")
  empty_str=$(printf '%s' "$empty_str" | tr ' ' '-')
  bar=$(printf "\033[%sm[%s%s %s%%]\033[0m" "$color" "$filled_str" "$empty_str" "$pct")
fi

# --- session $ cost + 5h rate-limit usage ---
cost_str=""
if [ -n "$cost_usd" ] && [ "$cost_usd" != "null" ]; then
  cost_str=$(printf '$%.2f' "$cost_usd")
fi

five_hour_str=""
if [ -n "$five_hour" ] && [ "$five_hour" != "null" ]; then
  five_hour_str=$(printf '5h:%.0f%%' "$five_hour")
fi

right_plain=""
if [ -n "$cost_str" ] && [ -n "$five_hour_str" ]; then
  right_plain="$cost_str  $five_hour_str"
elif [ -n "$cost_str" ]; then
  right_plain="$cost_str"
elif [ -n "$five_hour_str" ]; then
  right_plain="$five_hour_str"
fi

right=""
[ -n "$right_plain" ] && right=$(printf "\033[2m%s\033[0m" "$right_plain")

# --- assemble the right-hand group (model | bar | cost/rate-limit) ---
right_group=""
for seg in "$middle" "$bar" "$right"; do
  [ -z "$seg" ] && continue
  if [ -z "$right_group" ]; then
    right_group="$seg"
  else
    right_group="$right_group | $seg"
  fi
done

# --- right-align right_group against the left segment ---
strip_ansi() {
  printf '%s' "$1" | sed -E $'s/\x1b\\[[0-9;]*m//g'
}

term_width="${COLUMNS:-120}"
case "$term_width" in
  ''|*[!0-9]*) term_width=120 ;;
esac

# Claude Code's own box border/padding eats into $COLUMNS beyond what it
# reports, so reserve extra space on the right - tune this if the last
# segment still gets clipped/wrapped, or if there's too much empty space.
RIGHT_MARGIN=6

left_plain=$(strip_ansi "$left")
right_group_plain=$(strip_ansi "$right_group")

gap=$(( term_width - ${#left_plain} - ${#right_group_plain} - RIGHT_MARGIN ))
[ "$gap" -lt 1 ] && gap=1

gap_str=$(printf "%${gap}s" "")

printf "%s%s%s\n" "$left" "$gap_str" "$right_group"
