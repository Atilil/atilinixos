#!/usr/bin/env python3
# PreToolUse(Bash): GH_TOKEN can write (public_repo) but only issue, label and pull request
# creation writes are allowed, each one confirmed by the user; every other GitHub write is blocked.
# git push uses the user's SSH key, so GH_TOKEN's scopes do not limit it: pushes that rewrite or
# delete remote refs are blocked on every remote, protected or not. A push that names only topic
# branches goes through, since the forge protects the default branch and the user reviews each PR;
# any push that may reach the default branch (implicit refspec, HEAD, --all) is confirmed.
import json
import re
import shlex
import sys

READ_VERBS = {
    "list", "view", "status", "diff", "checks", "download", "watch", "search",
    "item-list", "field-list", "clone", "checkout", "verify", "check", "get",
}
READ_TOP = {"search", "status", "browse", "help", "version", "--version", "--help", "completion"}
ASK_VERBS = {
    "issue": {"create", "comment", "edit", "close", "reopen", "delete", "transfer",
              "pin", "unpin", "lock", "unlock"},
    "label": {"create", "edit", "delete", "clone"},
    "pr": {"create"},
}
GIT_VALUE_OPTS = {"-C", "-c", "--git-dir", "--work-tree", "--namespace", "--exec-path",
                  "--config-env", "--super-prefix", "--list-cmds"}
API_VALUE_FLAGS = {"-X", "--method", "-H", "--header", "-f", "-F", "--field", "--raw-field",
                   "--input", "-q", "--jq", "-t", "--template", "--cache", "--hostname", "-p", "--preview"}
API_BODY_FLAGS = {"-f", "-F", "--field", "--raw-field", "--input"}
ISSUE_PATH = re.compile(r"^/?repos/[^/]+/[^/]+/(issues|labels)(/|$)")
SEPARATORS = {";", "&&", "||", "|", "&", "(", ")", "\n", "|&"}
PUSH_DENY_FLAGS = {"--force", "--force-with-lease", "--force-if-includes", "--delete",
                   "--mirror", "--prune"}
PUSH_DENY_SHORT = set("fd")
PUSH_VALUE_FLAGS = {"-o", "--push-option", "--repo", "--receive-pack", "--exec"}
PUSH_ALL_FLAGS = {"--all", "--branches", "--tags"}
DEFAULT_BRANCHES = {"main", "master", "HEAD"}
TOKEN_VARS = {"GH_TOKEN", "GITHUB_TOKEN"}
TOKEN_ASSIGN = re.compile(r"^(GH_TOKEN|GITHUB_TOKEN)=")
HEREDOC = re.compile(r"<<-?\s*(['\"]?)(\w+)\1")


def api_verdict(args):
    method, body, endpoint, i = None, False, None, 0
    while i < len(args):
        a = args[i]
        if a.startswith("-X") and len(a) > 2:
            method = a[2:]
        elif a.startswith("--method="):
            method = a.split("=", 1)[1]
        elif a in API_VALUE_FLAGS:
            if a in ("-X", "--method") and i + 1 < len(args):
                method = args[i + 1]
            body = body or a in API_BODY_FLAGS
            i += 1
        elif a.split("=", 1)[0] in API_BODY_FLAGS:
            body = True
        elif not a.startswith("-") and endpoint is None:
            endpoint = a
        i += 1
    if endpoint == "graphql":
        return ("deny", "GraphQL mutation") if "mutation" in " ".join(args) else ("allow", "")
    method = (method or ("POST" if body else "GET")).upper()
    if method == "GET":
        return "allow", ""
    if endpoint and ISSUE_PATH.match(endpoint):
        return "ask", f"gh api {method} {endpoint}"
    return "deny", f"gh api {method} {endpoint}"


def gh_verdict(args):
    args = [a for a in args if a not in ("--help", "-h")] or ["help"]
    group = args[0]
    if group in READ_TOP:
        return "allow", ""
    if group == "api":
        return api_verdict(args[1:])
    verb = next((a for a in args[1:] if not a.startswith("-")), "")
    if group == "auth":
        return ("allow", "") if verb == "status" else ("deny", f"gh auth {verb}")
    if verb in ASK_VERBS.get(group, ()):
        return "ask", f"gh {group} {verb}"
    if verb in READ_VERBS:
        return "allow", ""
    return "deny", f"gh {group} {verb}".strip()


def push_verdict(args):
    for a in args:
        if a.split("=", 1)[0] in PUSH_DENY_FLAGS:
            return "deny", f"git push {a}"
        if a.startswith("-") and not a.startswith("--") and PUSH_DENY_SHORT & set(a[1:]):
            return "deny", f"git push {a}"
        if a.startswith(("+", ":")):
            return "deny", f"git push refspec {a}"
    if topic_only(args):
        return "allow", ""
    return "ask", " ".join(["git push", *args])


def topic_only(args):
    positional, i = [], 0
    while i < len(args):
        a = args[i]
        if a in PUSH_VALUE_FLAGS:
            i += 1
        elif a in PUSH_ALL_FLAGS:
            return False
        elif not a.startswith("-"):
            positional.append(a)
        i += 1
    refspecs = positional[1:]
    destinations = [r.split(":")[-1].removeprefix("refs/heads/") for r in refspecs]
    return bool(destinations) and all(d and d not in DEFAULT_BRANCHES for d in destinations)


def git_verdict(args):
    i = 0
    while i < len(args):
        a = args[i]
        if a in GIT_VALUE_OPTS:
            i += 2
            continue
        if a.startswith("-"):
            i += 1
            continue
        return push_verdict(args[i + 1:]) if a == "push" else ("allow", "")
    return "allow", ""


def strip_heredocs(command):
    kept, delimiter = [], None
    for line in command.split("\n"):
        if delimiter is not None:
            if line.strip() == delimiter:
                delimiter = None
            continue
        kept.append(line)
        m = HEREDOC.search(line)
        if m:
            delimiter = m.group(2)
    return "\n".join(kept)


def bypasses_token(segment):
    for i, t in enumerate(segment):
        if TOKEN_ASSIGN.match(t):
            return True
        if t in TOKEN_VARS and i > 0 and segment[i - 1] in ("-u", "--unset", "unset"):
            return True
    return False


def verdicts(command, depth=0):
    try:
        lex = shlex.shlex(command, posix=True, punctuation_chars="();<>|&\n")
        lex.whitespace = " \t\r"
        lex.whitespace_split = True
        lex.commenters = ""
        tokens = list(lex)
    except ValueError:
        if re.search(r"\b(gh|git|glab|tea|fj)\b", command):
            yield "deny", "unparsable Git or forge command"
        return
    segment = []
    for tok in tokens + [";"]:
        if tok in SEPARATORS or set(tok) <= set(";&|()<>\n"):
            if bypasses_token(segment):
                yield "deny", "GH_TOKEN override"
            for i, t in enumerate(segment):
                cli = t.rsplit("/", 1)[-1]
                if cli in {"glab", "tea", "fj"}:
                    args = segment[i + 1:]
                    if any(a in {"mr", "pr", "pulls", "pull", "merge-request"} for a in args) and "create" in args:
                        yield "ask", f"{cli} PR/MR creation"
                    break
                if t == "gh" or t.endswith("/gh"):
                    yield gh_verdict(segment[i + 1:])
                    break
                if t == "git" or t.endswith("/git"):
                    yield git_verdict(segment[i + 1:])
                    break
            segment = []
            continue
        runs_inner = segment[-1:] in (["-c"], ["-lc"], ["--command"], ["eval"]) or re.search(r"\$\(|`", tok)
        segment.append(tok)
        if depth < 3 and runs_inner and re.search(r"\b(gh|git|glab|tea|fj)\s", tok) and tok != command:
            yield from verdicts(tok, depth + 1)


def main():
    command = json.load(sys.stdin).get("tool_input", {}).get("command", "")
    results = list(verdicts(strip_heredocs(command)))
    denied = [why for v, why in results if v == "deny"]
    asked = [why for v, why in results if v == "ask"]
    if denied:
        print(f"Blocked by gh-guard: {', '.join(denied)}. Only issue, label and PR creation writes "
              "and non-forced pushes are allowed; give the user the command instead.", file=sys.stderr)
        sys.exit(2)
    if asked:
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "ask",
            "permissionDecisionReason": f"Remote write: {', '.join(asked)}",
        }}))
    sys.exit(0)


main()
