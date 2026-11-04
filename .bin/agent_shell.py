"""Shell parsing shared by the agent PreToolUse hooks (agent-godot-guard,
agent-approve). Not a command itself: the hooks import it from their own
directory.

The parser is deliberately shallow. It splits a command line into simple
commands on shell operators and newlines and strips the wrappers that only
change how a command runs. Callers that approve commands must refuse anything
this cannot see through (see `opaque`).
"""
import os
import re
import shlex

SEPARATORS = {"&&", "||", ";", "|", "&", "|&", "(", ")", ";;"}
ASSIGNMENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*=")
HEREDOC = re.compile(r"<<-?\s*(['\"]?)([A-Za-z_][A-Za-z0-9_]*)\1")

# Wrappers that may precede the real command word, and which of their options
# take a separate value.
WRAPPER_VALUE_OPTS = {
    "timeout": {"-s", "--signal", "-k", "--kill-after"},
    "env": {"-u", "--unset", "-C", "--chdir", "-S", "--split-string"},
    "nice": {"-n", "--adjustment"},
    "nohup": set(),
    "exec": {"-a"},
    "command": set(),
    "stdbuf": {"-i", "-o", "-e"},
    "xvfb-run": {"-n", "-s", "-e", "-f", "-p", "-w", "--server-num", "--server-args",
                 "--error-file", "--auth-file", "--xauth-protocol", "--wait"},
    "time": {"-f", "--format", "-o", "--output"},
}
NOT_A_LAUNCH = {"--version", "--help", "-h"}


def split_heredocs(command):
    """Returns (code_lines, bodies): the command's lines with heredoc bodies
    removed, and each body as (text, delimiter_was_quoted)."""
    code, bodies = [], []
    pending = []  # [(delimiter, quoted, collected_lines)]
    for line in command.splitlines():
        if pending:
            delimiter, quoted, collected = pending[0]
            if line.strip() == delimiter:
                bodies.append(("\n".join(collected), quoted))
                pending.pop(0)
            else:
                collected.append(line)
            continue
        code.append(line)
        pending = [(m.group(2), bool(m.group(1)), []) for m in HEREDOC.finditer(line)]
    for _, quoted, collected in pending:
        bodies.append(("\n".join(collected), quoted))
    return code, bodies


def segments(command, strict=False):
    """Yields each simple command's tokens, split on shell operators and
    newlines. Heredoc bodies are data, not commands, so they are skipped.

    A line shlex cannot tokenize (an unbalanced quote, usually a quoted string
    spanning lines) falls back to whitespace splitting, or raises ValueError
    when `strict`."""
    for line in split_heredocs(command)[0]:
        lexer = shlex.shlex(strip_comment(line), posix=True, punctuation_chars=True)
        lexer.whitespace_split = True
        lexer.commenters = ""  # shlex ends a word at `#`; bash does not
        try:
            tokens = list(lexer)
        except ValueError:
            if strict:
                raise
            tokens = line.split()
        current = []
        for token in tokens:
            if token in SEPARATORS:
                if current:
                    yield current
                current = []
            else:
                current.append(token)
        if current:
            yield current


def strip_comment(line):
    """Cuts a line at an unquoted `#` that starts a word, as bash does."""
    single = double = False
    i = 0
    while i < len(line):
        c = line[i]
        if c == "\\" and not single:
            i += 2
            continue
        if c == "'" and not double:
            single = not single
        elif c == '"' and not single:
            double = not double
        elif c == "#" and not single and not double and (i == 0 or line[i - 1] in " \t;&|()<>"):
            return line[:i]
        i += 1
    return line


def strip_wrappers(tokens):
    """Returns (assignments, wrappers, rest): leading VAR=value words, the
    wrapper commands in front of the real command, and the real command's
    tokens."""
    assignments, wrappers = [], []
    i = 0
    while i < len(tokens):
        word = tokens[i]
        if ASSIGNMENT.match(word):
            assignments.append(word)
            i += 1
            continue
        base = os.path.basename(word)
        if base not in WRAPPER_VALUE_OPTS:
            break
        wrappers.append(base)
        value_opts = WRAPPER_VALUE_OPTS[base]
        i += 1
        while i < len(tokens) and (tokens[i].startswith("-") or ASSIGNMENT.match(tokens[i])):
            if ASSIGNMENT.match(tokens[i]):
                assignments.append(tokens[i])
            i += 2 if tokens[i] in value_opts else 1
        if base == "timeout" and i < len(tokens):
            i += 1  # the duration
    return assignments, wrappers, tokens[i:]


def is_godot(word):
    """A Godot binary by path or name, or a variable holding one (`$GODOT`,
    `${GODOT:-godot}`, `$GODOT_BIN`)."""
    name = os.path.basename(word).lower()
    return name.lstrip('${"').startswith("godot") or "godot_bin" in name


def option_value(args, name):
    for k, arg in enumerate(args):
        if arg == name and k + 1 < len(args):
            return args[k + 1]
        if arg.startswith(name + "="):
            return arg.split("=", 1)[1]
    return None


def godot_launch(tokens):
    """Returns (under_xvfb, godot_args) if the segment launches Godot, else None."""
    _, wrappers, rest = strip_wrappers(tokens)
    if not rest or not is_godot(rest[0]):
        return None
    args = rest[1:]
    if any(arg in NOT_A_LAUNCH for arg in args):
        return None
    return "xvfb-run" in wrappers, args


def godot_problem(under_xvfb, args):
    """Why a Godot launch would disturb the user, or None if it is silent and
    off-screen."""
    if "--headless" in args or (option_value(args, "--display-driver") or "").lower() == "headless":
        return None
    if not under_xvfb:
        return "it would open a window on the user's display"
    # A project whose display driver is Wayland still reaches the desktop
    # under Xvfb, since xvfb-run leaves WAYLAND_DISPLAY set.
    if (option_value(args, "--display-driver") or "").lower() != "x11":
        return "under xvfb-run without `--display-driver x11` it can still open a Wayland window on the user's display"
    if (option_value(args, "--audio-driver") or "").lower() != "dummy":
        return "it would play the game's audio through the user's speakers"
    return None


def opaque(command):
    """Names the first construct whose effect the parser cannot see, or None.

    Command substitution, backticks and process substitution outside single
    quotes, `$` expansion anywhere a path could be computed, and an unquoted
    heredoc body that expands any of them."""
    code, bodies = split_heredocs(command)
    for line in code:
        found = _unquoted_expansion(line)
        if found:
            return found
    for text, quoted in bodies:
        if not quoted and ("$" in text or "`" in text):
            return "expansion in a heredoc body"
    return None


def _unquoted_expansion(line):
    single = double = False
    i = 0
    while i < len(line):
        c = line[i]
        if c == "\\" and not single:
            i += 2
            continue
        if c == "'" and not double:
            single = not single
        elif c == '"' and not single:
            double = not double
        elif not single:
            if c == "$":
                return "`$` expansion"
            if c == "`":
                return "backtick substitution"
            if not double and c in "<>" and line[i + 1:i + 2] == "(":
                return "process substitution"
        i += 1
    return None
