# Trials of validate-redirect.sh. Run after any change to the hook:
#   python .claude/hooks/validate-redirect.test.py
# The hook gets made-up requests on stdin: no command below is ever run, and
# nothing is written. Exit 0 = every case right, 1 = at least one wrong.
import json
import os
import subprocess
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
# Spelled as settings.json does. The hook finds the project from this path and
# needs its "/": called with "\" only, it would look at the wrong folder.
HOOK = ROOT + "/.claude/hooks/validate-redirect.sh"
GIT_BASH = r"C:\Program Files\Git\bin\bash.exe"  # plain "bash" may be WSL on Windows
BASH = GIT_BASH if os.path.exists(GIT_BASH) else "bash"

R = ROOT.replace("\\", "/")                                     # E:/x
M = "/" + R[0].lower() + R[2:] if R[1:2] == ":" else R          # /e/x
S = tempfile.gettempdir().replace("\\", "/") + "/elsewhere"     # outside the project
B, P = "Bash", "PowerShell"
NO, OK = 2, 0  # the exit code expected: refused, let through

CASES = [
    # Bash, refused
    (B, "echo x > src/a.txt", NO),
    (B, "echo x >src/a.txt", NO),
    (B, "echo x >> tests/a.txt", NO),
    (B, "echo x >| src/a.txt", NO),
    (B, "ls &> docs/a.txt", NO),
    (B, "ls 2> design/a.txt", NO),
    (B, "ls >& src/a.txt", NO),
    (B, f'echo x > "{M}/dossier absent/x.txt"', NO),
    (B, f'echo x > "{R}/src/x.txt"', NO),
    (B, f"echo x > '{ROOT}\\src\\x.txt'", NO),
    (B, "cat >> tests/x.gd <<'EOF'\nfunc a() -> void:\n\tpass # don't\nEOF", NO),
    (B, "cat <<EOF > src/x\na\nEOF", NO),
    (B, "cd src && echo x > a.txt", NO),
    (B, f'cd /tmp; echo x > a; cd - ; cd "{M}" && echo x > README.md', NO),
    (B, "D=src; echo x > $D/a.txt", NO),
    (B, 'for f in a b; do echo x > "src/$f.gd"; done', NO),
    (B, 'X="$(echo a > src/x)"', NO),
    (B, "(cd assets; echo x > a)", NO),
    (B, "bash -c 'echo x > src/a'", NO),
    (B, "echo x > production/notes.md", NO),
    (B, "echo x > stamp.txt", NO),
    (B, "echo x > production/qa/evidence/s/../../../../src/stamp.txt", NO),
    (B, 'echo "é → b" > src/é.txt', NO),
    (B, "if [ 1 ]; then echo x > .claude/settings.json; fi", NO),
    (B, "echo x > /dev/null > src/a", NO),
    (B, 'powershell -Command "echo x > src/a"', NO),
    # Bash, let through
    (B, "bash .claude/scripts/review-receipts.sh hash src/a.gd > production/qa/evidence/story-021-monster-variety/stamp.txt", OK),
    (B, f'cd "{M}"; bash x.sh hash a > "{M}/production/qa/evidence/story-1/stamp.txt"', OK),
    (B, "ls > /dev/null 2>&1", OK),
    (B, "ls 2>&1 | grep a >&2", OK),
    (B, f'S="{S}"; ls > "$S/a.txt" 2>&1; echo "exit $?"', OK),
    (B, f'cd "{S}" && ls > a.txt', OK),
    (B, "ls > /tmp/a.txt", OK),
    (B, 'F=$(mktemp); ls > "$F"', OK),
    (B, "grep '> src/a' f; echo \"a > src/b\"", OK),
    (B, "awk '$1 > 3 { print }' src/a", OK),
    (B, "[[ a > b ]] && (( 3 > 2 )) && echo $((4 > 1))", OK),
    (B, "git commit -F - <<'EOF'\nfeat: a > src/b\n\nCo-Authored-By: C <n@a.com>\nEOF", OK),
    (B, "git commit -m \"$(cat <<'EOF'\nl'essai > src/b\nEOF\n)\"", OK),
    (B, "# echo > src/a\nls", OK),
    (B, "sort < src/a > /dev/null", OK),
    (B, "diff <(ls) <(ls src) > /dev/null", OK),
    (B, 'python -c "print(1 > 2)"', OK),
    (B, "(cd src; ls); ls > /tmp/a", OK),
    (B, "echo a \\> src/b", OK),
    (B, "ls ~ > ~/a.txt", OK),
    # PowerShell, refused
    (P, '"x" > src/a.txt', NO),
    (P, '"x" >> src\\a.txt', NO),
    (P, "ls 2> docs\\a.txt", NO),
    (P, "ls *> docs/a.txt", NO),
    (P, '"x" >production/a.txt', NO),
    (P, f'"x" > "{ROOT}\\src\\a b.txt"', NO),
    (P, '$f = "src/a.txt"; "x" > $f', NO),
    (P, 'Set-Location src; "x" > a.txt', NO),
    (P, '& "x.exe" -a > src/a', NO),
    (P, "@'\nl'a > b\n'@ > src/a", NO),
    (P, "bash -c 'echo x > src/a'", NO),
    # PowerShell, let through
    (P, "ls > $null", OK),
    (P, "ls 2>$null", OK),
    (P, "ls 2>&1 | Out-Null", OK),
    (P, f'ls > "{S}/a.txt"', OK),
    (P, 'ls > "$env:TEMP\\a.txt"', OK),
    (P, "Write-Host 'a > src/b'", OK),
    (P, "git commit -m @'\na > src/b\n'@", OK),
    (P, "bash x.sh > production/qa/evidence/s1/stamp.txt", OK),
    (P, "if (3 -gt 2) { ls } # > src/a", OK),
    # build/ and reports/ at the root: let through
    (B, "ls > build/a.log", OK),
    (B, "ls >> reports/run/a.log 2>&1", OK),
    (B, f'ls > "{M}/build/web/a.log"', OK),
    (B, "cd reports && ls > a.log", OK),
    (P, "ls > build\\a.log", OK),
    (P, f'ls *> "{ROOT}\\reports\\a.log"', OK),
    # ... and only there: refused
    (B, "ls > build/../src/a.txt", NO),
    (B, "ls > src/build/a.txt", NO),
    (B, "ls > src/reports/a.txt", NO),
    (B, "ls > buildings/a.txt", NO),
    (B, "ls > reports.txt", NO),
    (B, "ls > build/a.log 2> src/a.txt", NO),
    (P, "ls > reports\\..\\src\\a.txt", NO),
]


def run_hook(tool, command):
    # The description holds a redirection too: only the command must be read.
    request = {"session_id": "s", "cwd": ROOT, "hook_event_name": "PreToolUse", "tool_name": tool,
               "tool_input": {"command": command, "description": "a > src/zzz"}}
    return subprocess.run([BASH, HOOK], input=json.dumps(request, ensure_ascii=False).encode(), capture_output=True)


sys.stdout.reconfigure(encoding="utf-8")
wrong = 0
times = []
for tool, command, expected in CASES:
    start = time.time()
    result = run_hook(tool, command)
    times.append(time.time() - start)
    # A refusal must carry its message: exit 2 alone could be a broken script.
    said = "Écriture refusée" in result.stderr.decode("utf-8", "replace")
    if result.returncode != expected or said != (expected == NO):
        wrong += 1
        print("WRONG", tool, repr(command), "-> exit", result.returncode, result.stderr.decode("utf-8", "replace")[:200])

# The two folders are let through because git ignores them: check it still does.
for folder in ("build", "reports"):
    if subprocess.run(["git", "check-ignore", "-q", folder + "/x.txt"], cwd=ROOT).returncode != 0:
        wrong += 1
        print("WRONG", folder + "/ is no longer ignored by git: remove its exception from the hook")

refused = sum(expected == NO for _, _, expected in CASES)
print(f"{len(CASES)} cases ({refused} refused, {len(CASES) - refused} let through), {wrong} wrong, "
      f"median {sorted(times)[len(times) // 2] * 1000:.0f} ms")
sys.exit(1 if wrong else 0)
