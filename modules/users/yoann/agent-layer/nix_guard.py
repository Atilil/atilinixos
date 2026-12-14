import os
import re
import shlex
import sys


HEAVY = re.compile(r"(?:nix (?:build|eval|flake check)|nh os (?:switch|boot))(?: |$)")
SEPARATORS = re.compile(r"[;&|()<>`]+")


def guarded(command, background):
    if "nix" not in command and "nh" not in command:
        return None
    lex = shlex.shlex(command.replace("\\\n", ""), posix=True, punctuation_chars=True)
    lex.whitespace_split = True
    lex.commenters = ""
    words = list(lex)
    matches = []
    for i, word in enumerate(words):
        if i and words[i - 1] in {"-c", "-lc", "--command", "eval"} and word != command and " " in word:
            if re.search(r"\b(?:nix\s+(?:build|eval|flake\s+check)|nh\s+os\s+(?:switch|boot))\b", word):
                raise ValueError("Run the Nix command directly.")
        name = os.path.basename(word)
        if name not in {"nix", "nh"}:
            continue
        j = i + 1
        while j < len(words) and words[j].startswith("-"):
            j += {
                "--option": 3,
                "--store": 2,
                "--extra-experimental-features": 2,
                "--experimental-features": 2,
                "--log-format": 2,
            }.get(words[j], 1)
        if HEAVY.match(" ".join([name, *words[j:j + 2]])):
            matches.append(i)
    if not matches:
        return None
    if background or matches != [0] or "\n" in command.strip() or any(SEPARATORS.fullmatch(w) for w in words):
        raise ValueError("Run one Nix operation at a time as a standalone foreground command.")
    lock = f"/run/user/{os.getuid()}/agent-nix.lock"
    return f"flock -n -E 75 {lock} {command.strip()}"


if __name__ == "__main__":
    try:
        print(guarded(sys.stdin.read(), sys.argv[1] == "background") or "")
    except ValueError as error:
        sys.exit(str(error))
