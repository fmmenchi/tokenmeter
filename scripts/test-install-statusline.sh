#!/bin/sh
# Runs install-statusline.sh against throwaway home directories, never the real one.
set -u
here=$(cd "$(dirname "$0")" && pwd)
fail=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: expected '$3', got '$2'"; fail=1; fi; }
run() { HOME="$1" "$here/install-statusline.sh" >"$1/out.txt" 2>&1; echo $?; }
newhome() { mktemp -d; }
cmd() { python3 -c "import json,sys;print(json.load(open(sys.argv[1])).get('statusLine',{}).get('command',''))" "$1"; }

h=$(newhome)
check "no Claude at all: exit 0" "$(run "$h")" 0
check "no Claude at all: nothing created" "$(ls -A "$h" | grep -v '^out.txt$' | wc -l | tr -d ' ')" 0

h=$(newhome); mkdir -p "$h/.claude"
check "no settings: exit 0" "$(run "$h")" 0
check "no settings: file created with the status line" "$(cmd "$h/.claude/settings.json")" "$h/.tokenmeter/claude-statusline.sh"
check "script copied and executable" "$([ -x "$h/.tokenmeter/claude-statusline.sh" ] && echo yes)" yes

h=$(newhome); mkdir -p "$h/.claude"
cat > "$h/.claude/settings.json" <<'JSON'
{"model":"sonnet","hooks":{"Stop":[{"hooks":[{"command":"echo \\033"}]}]}}
JSON
check "settings without status line: exit 0" "$(run "$h")" 0
check "status line added" "$(cmd "$h/.claude/settings.json")" "$h/.tokenmeter/claude-statusline.sh"
check "other keys kept" "$(python3 -c "import json,sys;d=json.load(open(sys.argv[1]));print(d['model'],d['hooks']['Stop'][0]['hooks'][0]['command'])" "$h/.claude/settings.json")" 'sonnet echo \033'
check "backup written" "$([ -f "$h/.claude/settings.json.tokenmeter.bak" ] && echo yes)" yes
before=$(cat "$h/.claude/settings.json")
check "second run: exit 0" "$(run "$h")" 0
check "second run: file unchanged" "$(cat "$h/.claude/settings.json")" "$before"

h=$(newhome); mkdir -p "$h/.claude"
printf '{"statusLine":{"type":"command","command":"/usr/local/bin/mine"}}' > "$h/.claude/settings.json"
check "other status line: exit 2" "$(run "$h")" 2
check "other status line: left alone" "$(cmd "$h/.claude/settings.json")" /usr/local/bin/mine
check "other status line: no backup made" "$([ -f "$h/.claude/settings.json.tokenmeter.bak" ] && echo yes || echo no)" no

h=$(newhome); mkdir -p "$h/.claude"
printf 'not json' > "$h/.claude/settings.json"
check "invalid settings: exit 1" "$(run "$h")" 1
check "invalid settings: untouched" "$(cat "$h/.claude/settings.json")" "not json"

# An account (ADR 0014): its own folder, the id as the command's argument, the seed entry untouched.
h=$(newhome); mkdir -p "$h/.claude" "$h/.claude-work"
check "account: exit 0" "$(HOME="$h" "$here/install-statusline.sh" claude-work "$h/.claude-work" >"$h/out.txt" 2>&1; echo $?)" 0
check "account: the command carries the id" "$(cmd "$h/.claude-work/settings.json")" "$h/.tokenmeter/claude-statusline.sh claude-work"
check "account: the default folder untouched" "$([ -f "$h/.claude/settings.json" ] && echo yes || echo no)" no
check "account: a bad id is refused" "$(HOME="$h" "$here/install-statusline.sh" 'no spaces' "$h/.claude-work" >/dev/null 2>&1; echo $?)" 1

# The status line script writes one file per account.
h=$(newhome)
check "script: the default file" "$(printf '{"rate_limits":{"a":1}}' | HOME="$h" "$here/claude-statusline.sh"; cat "$h/.tokenmeter/claude-statusline.json")" 'tokenmeter{"rate_limits":{"a":1}}'
check "script: a file per id" "$(printf '{"rate_limits":{"b":2}}' | HOME="$h" "$here/claude-statusline.sh" claude-work >/dev/null; cat "$h/.tokenmeter/claude-work-statusline.json")" '{"rate_limits":{"b":2}}'
check "script: the default file kept" "$(cat "$h/.tokenmeter/claude-statusline.json")" '{"rate_limits":{"a":1}}'
check "script: a bad id falls back to claude" "$(printf '{"rate_limits":{"c":3}}' | HOME="$h" "$here/claude-statusline.sh" '../x' >/dev/null; cat "$h/.tokenmeter/claude-statusline.json")" '{"rate_limits":{"c":3}}'
l='{"rate_limits":{"seven_day":{"used_percentage":40}}}'
check "script: a payload with limits is kept" "$(printf '%s' "$l" | HOME="$h" "$here/claude-statusline.sh" >/dev/null; cat "$h/.tokenmeter/claude-statusline.json")" "$l"
check "script: no limits leaves the last reading" "$(printf '{"model":{}}' | HOME="$h" "$here/claude-statusline.sh"; cat "$h/.tokenmeter/claude-statusline.json")" "tokenmeter$l"
check "script: null limits leave it too" "$(printf '{"rate_limits":null}' | HOME="$h" "$here/claude-statusline.sh" >/dev/null; cat "$h/.tokenmeter/claude-statusline.json")" "$l"
check "script: spaced JSON is read" "$(printf '{"rate_limits": {"a":1}}' | HOME="$h" "$here/claude-statusline.sh" >/dev/null; cat "$h/.tokenmeter/claude-statusline.json")" '{"rate_limits": {"a":1}}'

# Several sessions write one file: a session with no answer since its last write does not replace another session's limits.
h=$(newhome); f="$h/.tokenmeter/claude-statusline.json"
say() { printf '{"session_id":"%s","cost":{"total_api_duration_ms":%s},"rate_limits":{"seven_day":{"used_percentage":%s}}}' "$1" "$2" "$3" | HOME="$h" "$here/claude-statusline.sh" >/dev/null; }
used() { sed 's/.*"used_percentage":\([0-9]*\).*/\1/' "$f"; }
say idle 500 26
check "sessions: the first payload is kept" "$(used)" 26
say live 900 40
check "sessions: a session with a new answer replaces it" "$(used)" 40
say idle 500 26
check "sessions: an idle session does not bring its old limits back" "$(used)" 40
say resumed 0 26
check "sessions: nor does a session with no answer yet" "$(used)" 40
say live 900 41
check "sessions: the last writer rewrites its own file" "$(used)" 41
say idle 700 35
check "sessions: a lower figure from a new answer is written" "$(used)" 35
say idle 0 35; say live 900 41; say idle 120 42
check "sessions: a resumed session counts from 0 again" "$(used)" 42
check "sessions: one note per session" "$(ls "$h/.tokenmeter/claude-statusline.sessions" | wc -l | tr -d ' ')" 2

# No python3 on the PATH: the script must still finish and leave settings.json alone.
h=$(newhome); mkdir -p "$h/.claude" "$h/bin"
echo '{"model":"sonnet"}' > "$h/.claude/settings.json"
for tool in dirname cp mkdir chmod cat printf; do ln -s "$(command -v $tool)" "$h/bin/$tool" 2>/dev/null; done
PATH="$h/bin" HOME="$h" /bin/sh "$here/install-statusline.sh" >"$h/out.txt" 2>&1
check "no python3: exit 0" "$?" 0
check "no python3: settings untouched" "$(cat "$h/.claude/settings.json")" '{"model":"sonnet"}'
check "no python3: says what to do by hand" "$(grep -c 'by hand' "$h/out.txt")" 1

exit $fail
