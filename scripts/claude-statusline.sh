#!/bin/sh
# Claude Code status line for tokenmeter (ADR 0002): keeps the latest rate_limits JSON on disk.
# The payload carries the folder and the session of the person, not only the limits: it is readable by them alone.
# One argument, the id of the account's entry, names the file: <id>-statusline.json (ADR 0014); none means claude.
umask 077
dir="$HOME/.tokenmeter"
id="${1:-claude}"
case "$id" in *[!A-Za-z0-9._-]* | "") id=claude ;; esac
mkdir -p "$dir"
input=$(cat)
# A payload without limits (a session before its first answer, or rate_limits null) does not replace the last one that had
# them: the reading stays, and the app marks it stale by its age (ADR 0002).
# Every session writes this file, and each one sends the limits of its own last answer: an idle session sends old ones
# again when it draws its status line. So a session replaces what another session wrote only when it has had an answer
# since its own last write, seen by the API time it has spent (which starts again from 0 when a session is resumed); with
# none, it rewrites the file only if it is its own.
# A lower figure from a session with a new answer is written like any other.
field() { printf '%s' "$input" | sed -n "s/.*\"$1\": *\"\{0,1\}\([A-Za-z0-9-]*\).*/\1/p" | head -n 1; }
case "$input" in
*'"rate_limits":{'* | *'"rate_limits": {'*)
  file="$dir/$id-statusline.json"
  seen="$dir/$id-statusline.sessions"
  session=$(field session_id)
  spent=$(field total_api_duration_ms)
  case "$spent" in *[!0-9]* | "") session="" ;; esac
  if [ -n "$session" ] && [ -f "$file" ]; then
    last=$(cat "$seen/$session" 2>/dev/null)
    case "$last" in *[!0-9]* | "") last=0 ;; esac
    if [ "$spent" -eq 0 ] || [ "$spent" -eq "$last" ]; then
      writer=$(sed -n 's/.*"session_id": *"\([A-Za-z0-9-]*\)".*/\1/p' "$file" | head -n 1)
      [ "$writer" = "$session" ] || { printf 'tokenmeter'; exit 0; }
    fi
  fi
  printf '%s' "$input" > "$file.tmp" && mv "$file.tmp" "$file"
  if [ -n "$session" ]; then
    [ -d "$seen" ] || mkdir -p "$seen"
    [ -f "$seen/$session" ] || find "$seen" -type f -mtime +30 -exec rm -f {} +
    printf '%s' "$spent" > "$seen/$session"
  fi ;;
esac
printf 'tokenmeter'
