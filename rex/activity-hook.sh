#!/usr/bin/env bash
# Claude Code hook. Append one event to the activity log of the current Rex pane.
#
# Events: PreToolUse (one line per tool call) and Stop (the agent is idle).
# Log line: EPOCH<TAB>KIND<TAB>DETAIL
# Kinds: R read, E edit, W write, S search, B bash, O other tool, X stop.
# The log name comes from REX_BLOCK. The ticker reads the same log.

[ -n "${REX_BLOCK:-}" ] || exit 0

dir="$HOME/.local/state/rex/activity"
log="$dir/${REX_BLOCK//:/_}.log"
mkdir -p "$dir"

line=$(jq -r '
  (.cwd // "") as $cwd
  | (.tool_input // {}) as $t
  | def rel: if ($cwd != "") and startswith($cwd + "/") then .[($cwd | length) + 1:] else . end;
  def path: ($t.file_path // $t.notebook_path // "") | rel;
  if .hook_event_name == "Stop" then "X\t"
  elif .tool_name == "Read" then "R\t" + path
  elif (.tool_name == "Edit" or .tool_name == "MultiEdit" or .tool_name == "NotebookEdit") then "E\t" + path
  elif .tool_name == "Write" then "W\t" + path
  elif (.tool_name == "Grep" or .tool_name == "Glob") then "S\t" + ($t.pattern // "")
  elif .tool_name == "Bash" then "B\t" + (($t.command // "") | gsub("[\n\t]"; " ") | .[0:120])
  else "O\t" + (.tool_name // "unknown")
  end
' 2>/dev/null) || exit 0

[ -n "$line" ] || exit 0
printf '%s\t%s\n' "$(date +%s)" "$line" >>"$log"

# Keep the log small.
if [ "$(wc -c <"$log")" -gt 200000 ]; then
  tail -n 500 "$log" >"$log.tmp" && mv "$log.tmp" "$log"
fi
exit 0
