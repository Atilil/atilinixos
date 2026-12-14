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
GIT_TEXT = re.compile(
    r"^(?P<prefix>[ \t]*git[ \t]+(?:-C[ \t]+[-\w./]+[ \t]+)?"
    r"(?:log[ \t]+(?:[-\w./=]+[ \t]+)*--grep|"
    r"commit[ \t]+(?:[-\w./=]+[ \t]+)*(?:-m|--message))(?:=|[ \t]+))"
    r"""(?:'[^']*'|"[^"$`\\]*")(?=$|[\s;&|])"""
)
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
MATERIAL = re.compile(r"-----BEGIN [\w ]*PRIVATE KEY-----|AGE-SECRET-KEY-1|Authorization:\s*(?:Basic|Bearer)\s+", re.I)


def protected(path):
    return PROTECTED.search(path) or PROTECTED.search(str(Path(path).expanduser().resolve()))


def blocked(tool, args):
    if SECRET_TOOL.search(tool) or MATERIAL.search(json.dumps(args)):
        return True
    if tool == "execute":
        code = args if isinstance(args, str) else args.get("code", args.get("script", ""))
        calls = re.findall(r"""tools(?:\s*(?:\.\w+|\[['"][\w.-]+['"]\]))+""", code)
        return (
            not code or PROTECTED.search(code) or EXECUTABLE.search(code)
            or MANAGER.search(code) or any(map(SECRET_TOOL.search, calls))
        )
    if tool in {"patch", "apply_patch"}:
        patch = args if isinstance(args, str) else args["patchText"]
        return any(protected(path.strip()) for path in re.findall(
            r"^\s*\*\*\* (?:(?:Add|Update|Delete) File|Move to): (.+)$", patch, re.M
        ))
    if not isinstance(args, dict):
        return False
    for key in ("path", "file_path", "filePath", "notebook_path", "workdir", "cwd", "pattern", "include", "glob"):
        value = args.get(key)
        if isinstance(value, str) and (PROTECTED.search(value) if key in {"pattern", "include", "glob"} else protected(value)):
            return True
    if tool in {"shell", "bash"}:
        text = args.get("command", args.get("code", ""))
        if not text:
            return True
        return (
            PROTECTED.search(text) or MANAGER.search(text)
            or EXECUTABLE.search(GIT_TEXT.sub(r"\g<prefix>", text))
        )
    url = args.get("url", "")
    return bool(PROTECTED.search(url) or re.search(r"/v1/(?:secret|auth|sys|transit)/", url))


if __name__ == "__main__":
    sys.exit(int(bool(blocked(sys.argv[1].lower(), json.load(sys.stdin)))))
