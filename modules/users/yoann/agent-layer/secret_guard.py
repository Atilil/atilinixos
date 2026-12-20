import json
import re
import sys
from pathlib import Path


PROTECTED = re.compile(
    r"""(?:^|[/\s"'=:<>])(?:"""
    r"\.env(?:\.[\w.*-]+)?|\.envrc|\.netrc|\.npmrc|\.git-credentials|\.pypirc|"
    r"\.(?:vault|bao)-token|\.password-store|\.gnupg|\.aws/credentials|\.docker/config\.json|"
    r"\.kube/config|\.config/(?:sops/age|age|rbw|gh/hosts\.yml|gcloud)|\.local/share/opencode/auth\.json|"
    r"\.ssh/(?!config\b|known_hosts\b|authorized_keys\b|[^\s/]+\.pub\b)[^\s/]+|"
    r"id_(?:rsa|dsa|ecdsa|ed25519)(?!\.pub)|(?:auth|credentials|secrets?)(?:\.[\w-]+)*\.(?:json|ya?ml|toml|txt)|"
    r"(?:[\w-]+\.)+secrets?\.(?:json|ya?ml|toml|txt)|\.credentials\.json|"
    r"[^/\s]*\.(?:pem|p12|pfx|key|age|gpg|kdbx)|(?:run|var/run)/secrets(?:-for-users)?|"
    r"proc/(?:self|\d+)/environ|etc/(?:shadow|gshadow)"
    r""")(?=$|[/\s"';&|()<>,:])""", re.I
)
GIT_COMMAND = re.compile(
    r"(?:[-\w./= \t]+&&)*[ \t]*git[ \t]+(?:-C[ \t]+[-\w./]+[ \t]+)?"
    r"(log|commit)(?=[ \t])"
)
GIT_LITERAL = r"""(?:=|[ \t]+)('[^']*'|"[^"$`\\]*")(?=$|[\s;&|])"""
GIT_ARGUMENT = {
    "log": re.compile(r"[ \t]+(?:[-\w./=]+[ \t]+)*--grep" + GIT_LITERAL),
    "commit": re.compile(r"[ \t]+(?:[-\w./=]+[ \t]+)*(?:-m|--message)" + GIT_LITERAL),
}
EXECUTABLE = re.compile(
    r"""(?:^|[\s/;&|()`'"<>])(?:sops|age|age-keygen|rage|bao|openbao|vault|rbw|bw|bws|"""
    r"pass|op|gopass|keepassxc-cli|secret-tool|gpg2?|ssh-keygen|ssh-add|"
    r"git-credential[\w-]*|printenv|keyctl)"
    r"""(?=$|[\s;&|()`'"<>])""", re.I
)
MANAGER = re.compile(
    r"\b(?:gh|glab)\s+(?:auth|secret)\b|\bgit\s+credential\b|"
    r"\b(?:kubectl|oc)\b[^\n;|]*\bsecrets?\b|\b(?:docker|podman)\s+(?:login|secret)\b|"
    r"\b(?:aws\s+(?:secretsmanager|ssm)|gcloud\s+secrets|az\s+keyvault)\b|"
    r"(?:^|[;&|(\s])(?:env|export|set)\s*(?:$|[;&|)])|\b(?:os\.environ|process\.env|os\.getenv)\b|"
    r"\b(?:BAO_ADDR|VAULT_ADDR|X-Vault-Token|X-Bao-Token)\b|"
    r"(?:\$\{?|\b(?:export|unset)\s+)\w*(?:TOKEN|PASSWORD|PASSPHRASE|SECRET|API_KEY|PRIVATE_KEY)\b|"
    r"\b\w*(?:TOKEN|PASSWORD|PASSPHRASE|SECRET|API_KEY|PRIVATE_KEY)=",
    re.I,
)
SECRET_TOOL = re.compile(
    r"(?<![a-z0-9])(?:sops|age|openbao|bao|vault|rbw|bitwarden|1password|secrets?|credentials?|"
    r"passwords?|private_keys?|access_tokens?|api_keys?|tokens?)(?![a-z0-9])", re.I
)
SHELL_TOKEN = re.compile(
    r"""[ \t]*(?:(?P<op>\|\||&&|[;&|\n])|(?P<redirect>[12&]?>(?:/dev/null|&[12])(?=$|[\s;&|]))|"""
    r"""(?P<word>(?:[^\s'"\\;&|<>()`$]|\$\w+|\$\{\w+\}|'[^']*'|"(?:[^"\\$`]|\$\w+|\$\{\w+\})*")+))"""
)
TEST_OPERATOR = re.compile(r"-[bcdefghkLprsStuwxO]")
# Options that never print file contents; a revision is any argument without a dash.
GIT_LOG_OPTION = re.compile(
    r"[^-].*|-n|-\d+|--(?:oneline|all|follow|name-only|name-status|stat|shortstat|reverse|"
    r"no-merges|graph|abbrev-commit|decorate|(?:format|pretty|date|since|until|after|before|author|max-count)=.*)"
)
FIND_ACTION = re.compile(r"-(?:exec|execdir|ok|okdir|delete|fls|fprint0?|fprintf|files0-from)")
FIND_NAME = re.compile(r"-(?:i?name|i?path|i?wholename)")
# Options with the same meaning in grep and rg; any other option makes the pattern position uncertain.
SEARCH_FLAG = re.compile(
    r"-[cFHhiIlLnoqrRsvwx]+|-[ABCm]\d+|--(?:recursive|line-number|files-with-matches|count|ignore-case|"
    r"fixed-strings|word-regexp|hidden|no-ignore|(?:include|exclude|exclude-dir|glob|color|colour)=.*)"
)
SEARCH_VALUE_OPTION = {"-A", "-B", "-C", "-m", "-g", "--glob"}
SEARCH_COMMANDS = {"grep", "rg"}
GIT_LISTING_OPTION = re.compile(
    r"-[cdimotvnqz]|--(?:cached|deleted|modified|others|ignored|exclude-standard|error-unmatch|full-name|"
    r"verbose|non-matching|quiet|no-index)"
)
VAULT_API = re.compile(r"/v1/(?:secret|auth|sys|transit)/")
MATERIAL = re.compile(r"-----BEGIN [\w ]*PRIVATE KEY-----|AGE-SECRET-KEY-1|Authorization:\s*(?:Basic|Bearer)\s+", re.I)


def protected(path):
    return PROTECTED.search(path) or PROTECTED.search(str(Path(path).expanduser().resolve()))


def executable_text(text):
    command = GIT_COMMAND.match(text)
    if not command:
        return text
    argument = GIT_ARGUMENT[command[1]]
    parts = []
    start = 0
    pos = command.end()
    while match := argument.match(text, pos):
        parts.append(text[start:match.start(1)])
        start = pos = match.end()
    return "".join(parts) + text[start:]


def shell_segments(text):
    """Split simple shell commands into word spans, or None for any other construct."""
    segments, words, pos = [], [], 0
    while match := SHELL_TOKEN.match(text, pos):
        if match.end() == pos:
            break
        pos = match.end()
        if match["op"]:
            segments.append((words, match["op"]))
            words = []
        elif match["word"]:
            words.append(match.span("word"))
    if text[pos:].strip():
        return None
    segments.append((words, ""))
    return segments


def file_test(words):
    close = {"[": "]", "[[": "]]"}.get(words[0])
    args = list(enumerate(words))[1:]
    if close:
        if not args or args[-1][1] != close:
            return []
        args = args[:-1]
    indices = []
    while args:
        if args[0][1] in {"!", "-a", "-o"}:
            args = args[1:]
        elif len(args) > 1 and TEST_OPERATOR.fullmatch(args[0][1]):
            indices.append(args[1][0])
            args = args[2:]
        else:
            return []
    return indices


def git_names(words):
    i = 1
    while i < len(words) and words[i] in {"-C", "--no-pager"}:
        i += 2 if words[i] == "-C" else 1
    if i >= len(words):
        return []
    command, args = words[i], list(enumerate(words))[i + 1:]
    if command == "log":
        if "--" not in words[i:]:
            return []
        separator = words.index("--", i)
        if not all(GIT_LOG_OPTION.fullmatch(word) for word in words[i + 1:separator]):
            return []
        return list(range(separator + 1, len(words)))
    options = [word for _, word in args if word.startswith("-")]
    if command not in {"ls-files", "check-ignore"} or not all(map(GIT_LISTING_OPTION.fullmatch, options)):
        return []
    return [index for index, word in args if not word.startswith("-")]


def entry_names(words):
    """Return the operands of stat or ls -d, which never list what a directory holds."""
    if words[0] == "ls" and not any(re.fullmatch(r"-\w*d\w*|--directory", word) for word in words):
        return []
    return [i for i, word in enumerate(words) if i and not word.startswith("-")]


def find_names(words):
    """Return the -name and -path values: starting points stay checked, since find lists their contents."""
    if any(FIND_ACTION.fullmatch(word) for word in words):
        return []
    return [i + 1 for i in range(1, len(words) - 1) if FIND_NAME.fullmatch(words[i])]


def search_pattern(words):
    """Return the pattern of grep or rg: a search pattern names nothing to read."""
    patterns, positional, i = [], [], 1
    while i < len(words):
        if words[i] == "--":
            positional += range(i + 1, len(words))
            break
        if words[i] in {"-e", "--regexp"}:
            patterns.append(i + 1)
            i += 2
        elif words[i] in SEARCH_VALUE_OPTION:
            i += 2
        elif not words[i].startswith("-"):
            positional.append(i)
            i += 1
        elif SEARCH_FLAG.fullmatch(words[i]):
            i += 1
        else:
            return []
    patterns = patterns or positional[:1]
    return [i for i in patterns if i < len(words)]


DATA_ARGUMENTS = {
    "test": file_test, "[": file_test, "[[": file_test, "git": git_names,
    "ls": entry_names, "stat": entry_names, "find": find_names, **dict.fromkeys(SEARCH_COMMANDS, search_pattern),
}


def without_data_arguments(text):
    """Hide arguments that a command only uses as names, never reading what they designate."""
    segments = shell_segments(text)
    # $_ repeats the previous command's last argument, which may be a hidden name.
    if not segments or re.search(r"\$\{?_\b", text):
        return text
    spans = []
    for words, operator in segments:
        values = [re.sub(r"""'([^']*)'|"([^"]*)\"""", r"\1\2", text[start:end]) for start, end in words]
        if not values:
            continue
        # A pipe would hand the listed names to a command that may read them; a search pattern names nothing.
        piped = operator == "|" and values[0] not in SEARCH_COMMANDS
        if not piped and (data_indices := DATA_ARGUMENTS.get(values[0])):
            spans += [words[i] for i in data_indices(values)]
    for start, end in sorted(spans, reverse=True):
        text = text[:start] + "_" + text[end:]
    return text


def found(rule, regex, text):
    """Name the rule and the matched text (a name or path, never a value) for the block message."""
    match = regex.search(text)
    return f"{rule}: {match[0].strip()[:60]}" if match else ""


def blocked(tool, args):
    """Return why the call is blocked, or an empty string when it may run."""
    if SECRET_TOOL.search(tool):
        return f"secret tool: {tool}"
    if MATERIAL.search(json.dumps(args)):
        return "secret material in the arguments"
    if tool == "execute":
        code = args if isinstance(args, str) else args.get("code", args.get("script", ""))
        calls = re.findall(r"""tools(?:\s*(?:\.\w+|\[['"][\w.-]+['"]\]))+""", code)
        return (
            ("" if code else "empty script")
            or found("protected path", PROTECTED, code)
            or found("secret command", EXECUTABLE, code)
            or found("secret manager or environment read", MANAGER, code)
            or next((f"secret tool: {call}" for call in calls if SECRET_TOOL.search(call)), "")
        )
    if tool in {"patch", "apply_patch"}:
        patch = args if isinstance(args, str) else args["patchText"]
        paths = re.findall(r"^\s*\*\*\* (?:(?:Add|Update|Delete) File|Move to): (.+)$", patch, re.M)
        return next((f"protected path: {path.strip()}" for path in paths if protected(path.strip())), "")
    if not isinstance(args, dict):
        return ""
    for key in ("path", "file_path", "filePath", "notebook_path", "workdir", "cwd", "pattern", "include", "glob"):
        value = args.get(key)
        if isinstance(value, str) and (PROTECTED.search(value) if key in {"pattern", "include", "glob"} else protected(value)):
            return f"protected path in {key}: {value[:60]}"
    if tool in {"shell", "bash"}:
        text = args.get("command", args.get("code", ""))
        if not text:
            return "empty command"
        if reason := found("secret manager or environment read", MANAGER, text):
            return reason
        text = without_data_arguments(text)
        return found("protected path", PROTECTED, text) or found("secret command", EXECUTABLE, executable_text(text))
    url = args.get("url", "")
    return found("protected URL", PROTECTED, url) or found("protected URL", VAULT_API, url)


if __name__ == "__main__":
    reason = blocked(sys.argv[1].lower(), json.load(sys.stdin))
    print(reason)
    sys.exit(int(bool(reason)))
