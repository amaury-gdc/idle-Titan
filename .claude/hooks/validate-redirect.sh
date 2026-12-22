#!/bin/bash
# Claude Code PreToolUse hook: refuses a Bash or PowerShell redirection
# (>, >>, >|, &>, 2>, *>) whose target is a file of this project. Project files
# are changed with Edit and Write only (CLAUDE.md, "Collaboration Protocol"): a
# redirection skips the write checks. Permission rules cannot do this for Bash:
# a pattern holding ">" was not seen to match a redirection (tried 2026-12-22).
#
# Exceptions: production/qa/evidence/<story>/stamp.txt, which /dev-story writes
# with review-receipts.sh, and build/ and reports/ at the project root, which
# hold generated output that git ignores.
#
# Not covered, on purpose: sed -i, tee, perl -i, Set-Content, Add-Content and
# Out-File (deny rules in settings.json), and cp, mv, or a script that opens a
# file itself. A target that cannot be known from the command text
# (> "$(mktemp)", an unknown variable first in the path) goes through: this
# guards against a slip, it is not a sandbox.
#
# Exit 2 = refused, stderr goes to Claude. Exit 0 = everything else, and every
# case where the check cannot run.
#
# After any change, run its trials: python .claude/hooks/validate-redirect.test.py
#
# Input schema (PreToolUse for Bash and PowerShell):
# { "cwd": "...", "tool_name": "Bash", "tool_input": { "command": "..." } }

INPUT=$(cat)

# Most commands redirect nothing: leave before starting any process.
case "$INPUT" in
  *'"tool_input"'*'>'*|*'"tool_input"'*'\u003'[eE]*) ;;
  *) exit 0 ;;
esac

# The project is the one this script belongs to, whatever the working directory
# (a throwaway clone must not become "the project").
cd "${BASH_SOURCE[0]%/*}/../.." 2>/dev/null || exit 0
# pwd -W: the Windows spelling, which Git Bash mounts such as /tmp hide.
ROOT=$(pwd -W 2>/dev/null || pwd)

HITS=$(printf '%s' "$INPUT" | RG_ROOT="$ROOT" LC_ALL=C awk '
  { buf = buf (NR > 1 ? "\n" : "") $0 }

  # The decoded JSON string at key; "" when there is none. A quote inside a
  # JSON string is always escaped, so "key" in the text of a value never matches.
  function field(s, key,    i, c, out, h) {
    if (!match(s, "\"" key "\"[ \t\r\n]*:[ \t\r\n]*\"")) return ""
    out = ""
    for (i = RSTART + RLENGTH; i <= length(s); i++) {
      c = substr(s, i, 1)
      if (c == "\"") break
      if (c != "\\") { out = out c; continue }
      c = substr(s, ++i, 1)
      if (c == "n") out = out "\n"
      else if (c == "t") out = out "\t"
      else if (c == "u") {
        h = tolower(substr(s, i + 1, 4)); i += 4
        out = out (h == "003e" ? ">" : h == "003c" ? "<" : h == "0026" ? "&" : h == "0027" ? SQ : "?")
      } else if (c !~ /[rbf]/) out = out c
    }
    return out
  }

  # An absolute path with / only, no "." or "..", and on Windows one spelling
  # (/e/x and E:\x are e:/x). A path whose start is unknown stays unknown (U).
  function norm(p, cwd,    n, a, i, k, st, out) {
    gsub(/\\/, "/", p)
    if (substr(p, 1, 1) == U) return U
    if (p !~ /^\// && p !~ /^[A-Za-z]:/) {
      if (cwd == U) return U
      p = cwd "/" p
    }
    if (WIN) {
      sub(/^\/cygdrive\//, "/", p)
      if (p ~ /^\/[A-Za-z](\/|$)/) p = substr(p, 2, 1) ":" substr(p, 3)
      p = tolower(p)
    }
    n = split(p, a, "/"); k = 0
    for (i = 1; i <= n; i++) {
      if (a[i] == "" || a[i] == ".") continue
      if (a[i] == "..") { if (k > 0) k--; continue }
      st[++k] = a[i]
    }
    out = (p ~ /^\//) ? "/" : ""
    for (i = 1; i <= k; i++) out = out (i > 1 ? "/" : "") st[i]
    return out
  }

  # A redirection target: kept when it is a file of the project.
  function check(t, cwd,    p) {
    if (t == "") return
    p = norm(t, cwd)
    if (index(p, ROOT "/") != 1) return
    p = substr(p, length(ROOT) + 2)
    if (p ~ /^production\/qa\/evidence\/[^\/]+\/stamp\.txt$/) return
    if (p ~ /^(build|reports)\//) return
    gsub(U, "...", p); gsub(/\n/, " ", p)
    if (!(p in seen)) { seen[p] = 1; hits = hits (hits == "" ? "" : ", ") p }
  }

  # A variable: set earlier in the command, else from the environment.
  function val(name, cwd,    k) {
    if (name in V) return V[name]
    if (name == "PWD" || name == "$pwd") return cwd
    if (substr(name, 1, 5) == "$env:") {
      for (k in ENVIRON) if (tolower(k) == substr(name, 6)) return ENVIRON[k]
      return U
    }
    if (name == "$home") name = "HOME"
    return (name in ENVIRON) ? ENVIRON[name] : U
  }

  # The index of the ) that closes the ( at i, quotes skipped.
  function closing(s, i, esc,    n, c, d, q) {
    n = length(s); d = 0; q = ""
    for (; i <= n; i++) {
      c = substr(s, i, 1)
      if (c == esc && q != SQ) { i++; continue }
      if (q == "\"" && c == "$" && substr(s, i + 1, 1) == "(") { i = closing(s, i + 1, esc); continue }
      if (q != "") { if (c == q) q = ""; continue }
      if (c == "\"" || c == SQ) q = c
      else if (c == "(") d++
      else if (c == ")" && --d == 0) return i
    }
    return n + 1
  }

  # Drops here-doc bodies: they are data, and full of ">" and quotes.
  function noheredoc(s,    n, a, i, j, d, tabs, t, out) {
    n = split(s, a, "\n"); out = ""
    for (i = 1; i <= n; i++) {
      out = out (i > 1 ? "\n" : "") a[i]
      if (!match(a[i], HD) || substr(a[i], RSTART, 3) == "<<<" || (RSTART > 1 && substr(a[i], RSTART - 1, 1) == "<")) continue
      d = substr(a[i], RSTART, RLENGTH); tabs = (d ~ /^<<-/)
      sub(/^<<-?[ \t]*/, "", d); gsub(/["\\]/, "", d); gsub(SQ, "", d)
      for (j = i + 1; j <= n; j++) {
        t = a[j]; if (tabs) sub(/^\t+/, "", t)
        if (t == d) { i = j; break }
      }
    }
    return out
  }

  # ---- Bash ----

  # The value of the $... at i; DE is the index after it.
  function dollar(s, i, cwd,    c, j, t) {
    c = substr(s, i + 1, 1)
    if (c == "(") {
      j = closing(s, i + 1, "\\"); t = substr(s, i + 2, j - i - 2)
      if (substr(t, 1, 1) != "(") bash(t, cwd)
      DE = j + 1
      return (t ~ /^[ \t]*pwd[ \t]*$/) ? cwd : U
    }
    if (c == "{") {
      j = index(substr(s, i), "}"); if (j == 0) j = length(s) - i + 1
      t = substr(s, i + 2, j - 3); DE = i + j
      return (t ~ /^[A-Za-z_][A-Za-z0-9_]*$/) ? val(t, cwd) : U
    }
    if (match(substr(s, i + 1), /^[A-Za-z_][A-Za-z0-9_]*/)) { DE = i + 1 + RLENGTH; return val(substr(s, i + 1, RLENGTH), cwd) }
    if (c ~ /[0-9?#!@*$-]/) { DE = i + 2; return U }
    DE = i + 1
    return "$"
  }

  # The word at i, quotes removed and variables replaced; WE is the index after it.
  function word(s, i, cwd,    n, c, d, j, w) {
    n = length(s); w = ""
    if (substr(s, i) ~ /^~(\/|[ \t\n;&|)]|$)/) { w = val("HOME", cwd); i++ }
    while (i <= n) {
      c = substr(s, i, 1)
      if (c ~ /[ \t\n;&|()<>]/) break
      if (c == "\\") { d = substr(s, i + 1, 1); if (d != "\n") w = w d; i += 2; continue }
      if (c == SQ) {
        j = index(substr(s, i + 1), SQ); if (j == 0) j = n - i + 1
        w = w substr(s, i + 1, j - 1); i += j + 1; continue
      }
      if (c == "\"") {
        for (i++; i <= n && (c = substr(s, i, 1)) != "\""; ) {
          if (c == "\\") { d = substr(s, i + 1, 1); w = w ((d == "\n") ? "" : (d ~ /[$`"\\]/) ? d : "\\" d); i += 2 }
          else if (c == "$") { d = dollar(s, i, cwd); w = w d; i = DE }
          else { w = w c; i++ }
        }
        i++; continue
      }
      if (c == "$") {
        d = substr(s, i + 1, 1)
        if (d == SQ || d == "\"") { i++; continue }
        d = dollar(s, i, cwd); w = w d; i = DE; continue
      }
      if (c == "`") {
        j = index(substr(s, i + 1), "`"); if (j == 0) j = n - i + 1
        bash(substr(s, i + 1, j - 1), cwd); w = w U; i += j + 1; continue
      }
      w = w c; i++
    }
    WE = i
    return w
  }

  function bash(s, cwd,    n, i, j, c, d, w, start, cmd, prev, test, moved) {
    n = length(s); i = 1; start = 1; cmd = ""; prev = ""; test = 0; moved = 0
    while (i <= n) {
      c = substr(s, i, 1); d = substr(s, i + 1, 1)
      if (c == " " || c == "\t") { i++; continue }
      if (c == "\\" && d == "\n") { i += 2; continue }
      if (test && c ~ /[&|()<>]/) { i++; continue }       # [[ a > b ]] compares
      if (c == "\n" || c == ";" || c == "|" || (c == "&" && d != ">")) { i++; start = 1; cmd = ""; prev = ""; moved = 0; continue }
      if (c == "#") { while (i <= n && substr(s, i, 1) != "\n") i++; continue }
      if (c == "(") {
        j = closing(s, i, "\\")
        if (d != "(") bash(substr(s, i + 1, j - i - 1), cwd)   # (( a > b )) computes
        i = j + 1; continue
      }
      if (c == ")") { i++; start = 1; continue }          # the end of a case pattern
      if (c == "<" && d != ">") { i++; continue }
      if (c == ">" || c == "&" || c == "<") {
        if (c != ">") i++
        d = substr(s, ++i, 1); j = 0
        if (d == "(") continue                            # >(command)
        if (d == ">" || d == "|") i++
        else if (d == "&") { i++; j = 1 }
        while (substr(s, i, 1) ~ /^[ \t]$/) i++
        w = word(s, i, cwd); i = WE
        if (!(j && w ~ /^([0-9]+-?|-)$/)) check(w, cwd)   # 2>&1 is not a file
        continue
      }
      j = i; w = word(s, i, cwd); i = WE
      if (i == j) { i++; continue }
      if (match(substr(s, j), /^[A-Za-z_][A-Za-z0-9_]*=/) && (start || cmd ~ /^(export|local|declare|readonly)$/)) {
        V[substr(s, j, RLENGTH - 1)] = substr(w, RLENGTH + 1); continue
      }
      if (start) {
        if (w == "[[") { test = 1; start = 0 }
        else if (w !~ /^(if|then|elif|else|while|until|do|!|[{}]|time|exec|command)$/) { cmd = w; start = 0; sub(/.*[\/\\]/, "", cmd); sub(/\.exe$/, "", cmd) }
        prev = w; continue
      }
      if (w == "]]") test = 0
      else if (prev == "for") V[w] = U
      else if (cmd ~ /^(cd|pushd)$/ && !moved && w !~ /^-./) { cwd = (w == "-") ? U : norm(w, cwd); moved = 1 }
      else if (cmd == "eval" || (cmd ~ /^(ba|z|da)?sh$/ && prev ~ /^-[a-z]*c$/)) bash(noheredoc(w), cwd)
      else if (cmd ~ /^(pwsh|powershell)$/ && tolower(prev) ~ /^-c(ommand)?$/) ps(w, cwd)
      prev = w
    }
  }

  # ---- PowerShell ----

  function psdollar(s, i, cwd,    j) {
    if (substr(s, i + 1, 1) == "(") { j = closing(s, i + 1, "`"); ps(substr(s, i + 2, j - i - 2), cwd); DE = j + 1; return U }
    if (match(substr(s, i + 1), /^\{[^}]*\}/)) { DE = i + 1 + RLENGTH; return val("$" tolower(substr(s, i + 2, RLENGTH - 2)), cwd) }
    if (match(substr(s, i + 1), /^([A-Za-z]+:)?[A-Za-z0-9_]+/)) { DE = i + 1 + RLENGTH; return val("$" tolower(substr(s, i + 1, RLENGTH)), cwd) }
    DE = i + 1
    return "$"
  }

  function psword(s, i, cwd,    n, c, d, j, w) {
    n = length(s); w = ""
    if (substr(s, i, 2) ~ /^~[\/\\]/) { w = val("HOME", cwd); i++ }
    while (i <= n) {
      c = substr(s, i, 1)
      if (c ~ /[ \t\n;&|(){},<>]/) break
      if (c == "`") { w = w substr(s, i + 1, 1); i += 2; continue }
      if (c == SQ || c == "\"") {
        for (j = i + 1; j <= n; ) {
          d = substr(s, j, 1)
          if (d == c) { if (substr(s, j + 1, 1) != c) break; w = w c; j += 2 }
          else if (c == "\"" && d == "`") { w = w substr(s, j + 1, 1); j += 2 }
          else if (c == "\"" && d == "$") { d = psdollar(s, j, cwd); w = w d; j = DE }
          else { w = w d; j++ }
        }
        i = j + 1; continue
      }
      if (c == "$") { d = psdollar(s, i, cwd); w = w d; i = DE; continue }
      w = w c; i++
    }
    WE = i
    return w
  }

  function ps(s, cwd,    n, i, j, c, d, w, name, start, cmd, prev) {
    n = length(s); i = 1; start = 1; cmd = ""; prev = ""
    while (i <= n) {
      c = substr(s, i, 1); d = substr(s, i + 1, 1)
      if (c == " " || c == "\t") { i++; continue }
      if (c == "`" && d == "\n") { i += 2; continue }
      if (c == "@" && (d == SQ || d == "\"")) {           # here-string
        j = index(substr(s, i + 2), "\n" d "@"); if (j == 0) return
        i += j + 4; start = 0; continue
      }
      if (c == "<" && d == "#") { j = index(substr(s, i), "#>"); if (j == 0) return; i += j + 1; continue }
      if (c == "#") { while (i <= n && substr(s, i, 1) != "\n") i++; continue }
      if (c ~ /[\n;|&(){}]/) { i++; start = 1; cmd = ""; prev = ""; continue }
      if (c == ">") {
        if (d == ">") i++
        i++
        if (substr(s, i, 1) == "&") { i += 2; continue }  # 2>&1
        while (substr(s, i, 1) ~ /^[ \t]$/) i++
        if (tolower(substr(s, i, 5)) == "$null") { i += 5; continue }
        w = psword(s, i, cwd); i = WE; check(w, cwd); continue
      }
      j = i; w = psword(s, i, cwd); i = WE
      if (i == j) { i++; continue }
      if (start && match(substr(s, j), /^\$[A-Za-z0-9_]+[ \t]*=[ \t]*/)) {
        name = substr(s, j, RLENGTH); i = j + RLENGTH; sub(/[ \t]*=.*/, "", name)
        w = (substr(s, i, 2) ~ /^@/) ? U : psword(s, i, cwd)
        V[tolower(name)] = (w != U && WE > i && substr(s, WE) ~ /^[ \t]*([\n;]|$)/) ? w : U
        if (w != U) i = WE
        start = 1; continue
      }
      if (start) { cmd = tolower(w); start = 0; sub(/.*[\/\\]/, "", cmd); sub(/\.exe$/, "", cmd) }
      else if (cmd ~ /^(cd|sl|chdir|set-location|push-location|pushd)$/ && w !~ /^-/) { cwd = norm(w, cwd); cmd = "" }
      else if (cmd ~ /^(ba)?sh$/ && prev ~ /^-[a-z]*c$/) bash(noheredoc(w), cwd)
      else if (cmd ~ /^(pwsh|powershell)$/ && tolower(prev) ~ /^-c(ommand)?$/) ps(w, cwd)
      prev = w
    }
  }

  END {
    SQ = sprintf("%c", 39); U = "\001"
    HD = "<<-?[ \t]*(\"[^\"]*\"|" SQ "[^" SQ "]*" SQ "|\\\\?[A-Za-z_][A-Za-z0-9_]*)"
    WIN = (ENVIRON["OS"] == "Windows_NT"); hits = ""
    ROOT = norm(ENVIRON["RG_ROOT"], "/")
    at = index(buf, "\"tool_input\"")
    cwd = field(substr(buf, 1, at - 1), "cwd")
    tool = field(buf, "tool_name")
    cmdline = field(substr(buf, at), "command")
    cwd = (cwd == "") ? ROOT : norm(cwd, ROOT)
    if (tool == "PowerShell") ps(cmdline, cwd)
    else if (tool == "Bash") bash(noheredoc(cmdline), cwd)
    if (hits != "") print hits
  }' 2>/dev/null)

[ -n "$HITS" ] || exit 0

cat >&2 <<EOF
Écriture refusée : cette commande redirige sa sortie vers un fichier du projet ($HITS).
Utilise l'outil Edit pour modifier un fichier existant, ou Write pour en créer un. Ne refais pas la même écriture par un autre moyen shell.
Seules exceptions : production/qa/evidence/<story>/stamp.txt, et les dossiers build/ et reports/ à la racine, que git ignore. Pour une sortie temporaire, redirige vers le dossier scratchpad, hors du projet.
EOF
exit 2
