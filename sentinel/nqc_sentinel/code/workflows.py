"""GitHub Actions workflow hardening checks.

Line-based on purpose: the standard library has no YAML parser and these checks
only need keys, indentation and expressions. It reads; it never runs anything.
"""
from __future__ import annotations

import re
from pathlib import Path

from ..model import Finding, Severity

_USES = re.compile(r"^\s*(?:-\s+)?uses:\s*[\"']?([^\"'\s#]+)")
_RUN = re.compile(r"^(\s*)(?:-\s+)?run:\s*(.*)$")
_SHA = re.compile(r"[0-9a-f]{40}")
# Values an outside contributor controls; interpolating them into a shell is injection.
_UNTRUSTED = re.compile(
    r"\$\{\{[^}]*\bgithub\.(?:head_ref|event\.(?:issue\.(?:title|body)|"
    r"pull_request\.(?:title|body|head\.ref|head\.label|head\.repo\.default_branch)|"
    r"comment\.body|review\.body|review_comment\.body|discussion\.(?:title|body)|"
    r"pages\.[^}]*page_name|head_commit\.(?:message|author\.(?:name|email))|"
    r"commits[^}]*(?:message|author\.(?:name|email))|workflow_run\.(?:head_branch|"
    r"head_commit\.message|display_title)))[^}]*\}\}")
_PIPE_SHELL = re.compile(r"\b(?:curl|wget)\b[^|\n]*\|\s*(?:sudo\s+)?(?:ba|z|da)?sh\b")
_PR_HEAD = re.compile(r"github\.event\.pull_request\.head\.(?:sha|ref)|github\.head_ref|"
                      r"refs/pull/\$\{\{")


def _run_blocks(lines: list[str]):
    """Yield (line number, text) for every line of shell inside run: steps."""
    i = 0
    while i < len(lines):
        match = _RUN.match(lines[i])
        if not match:
            i += 1
            continue
        key_col = len(match.group(1)) + (2 if lines[i].lstrip().startswith("-") else 0)
        rest = match.group(2).strip()
        if rest and not re.match(r"^[|>][+-]?\d*\s*(#.*)?$", rest):
            yield i + 1, rest
            i += 1
            continue
        i += 1
        while i < len(lines):
            line = lines[i]
            if line.strip() and len(line) - len(line.lstrip()) <= key_col:
                break
            if line.strip():
                yield i + 1, line.strip()
            i += 1


def scan_workflow(text: str, relpath: str) -> list[Finding]:
    lines = text.splitlines()
    code = [re.sub(r"\s+#.*$", "", line) for line in lines]  # drop trailing comments
    joined = "\n".join(code)
    out = []

    def add(rule, severity, title, evidence, fix, lineno=0):
        out.append(Finding(rule, severity, title, evidence, fix, "ci",
                           f"{relpath}:{lineno}" if lineno else relpath))

    for lineno, line in enumerate(code, 1):
        match = _USES.match(line)
        if not match:
            continue
        ref = match.group(1)
        if ref.startswith(("./", "../")) or (ref.startswith("docker://") and "@sha256:" in ref):
            continue
        name, _, version = ref.partition("@")
        if _SHA.fullmatch(version):
            continue
        first_party = name.split("/")[0].lower() in ("actions", "github")
        add("CI-UNPINNED-ACTION", Severity.LOW if first_party else Severity.MEDIUM,
            "Acción sin fijar a un commit: quien controle esa etiqueta puede cambiar el "
            "código que corre con tus secretos",
            f"uses: {ref[:100]}",
            "Fijar la acción al SHA completo del commit (con la versión en un comentario).",
            lineno)

    targets_pr = bool(re.search(r"^\s*(?:-\s+|[\"']?on[\"']?\s*:.*)?\bpull_request_target\b", joined, re.M))
    if targets_pr:
        if _PR_HEAD.search(joined):
            add("CI-PWN-REQUEST", Severity.CRITICAL,
                "El workflow ejecuta código de un pull request externo con acceso a los "
                "secretos del repositorio",
                "pull_request_target junto con checkout del head del PR",
                "Usar `pull_request` para compilar o probar código no confiable; reservar "
                "`pull_request_target` para tareas que no hagan checkout del PR.")
        else:
            add("CI-PR-TARGET", Severity.MEDIUM,
                "El workflow usa pull_request_target, que corre con secretos ante PRs externos",
                "Disparador pull_request_target",
                "Confirmar que nunca hace checkout ni ejecuta contenido del PR; preferir "
                "`pull_request`.")

    if not re.search(r"^\s*permissions:", joined, re.M):
        add("CI-NO-PERMISSIONS", Severity.MEDIUM,
            "El workflow no limita los permisos de su token",
            "Sin bloque permissions:",
            "Agregar `permissions: contents: read` al inicio y ampliar solo por job.")
    if re.search(r"^\s*permissions:\s*write-all\b", joined, re.M):
        add("CI-WRITE-ALL", Severity.HIGH,
            "El token del workflow tiene todos los permisos de escritura",
            "permissions: write-all",
            "Declarar solo los permisos que cada job necesita.")

    for lineno, shell in _run_blocks(code):
        hit = _UNTRUSTED.search(shell)
        if hit:
            add("CI-SCRIPT-INJECTION", Severity.HIGH,
                "Texto controlado por terceros se inserta directo en un comando: permite "
                "ejecutar código en el runner",
                hit.group(0)[:100],
                "Pasar el valor por `env:` y usarlo como variable entre comillas "
                "(\"$VALOR\"), nunca con ${{ }} dentro de run.", lineno)
        if _PIPE_SHELL.search(shell):
            add("CI-PIPE-TO-SHELL", Severity.MEDIUM,
                "Se descarga un script de internet y se ejecuta sin verificarlo",
                shell[:100],
                "Descargar a un archivo, verificar su checksum fijo y entonces ejecutarlo.",
                lineno)
    return out


def scan_workflows(root: str | Path, extra_dirs: list[str] | None = None):
    """Scan .github/workflows plus any extra directories. Returns (findings, file count)."""
    root = Path(root)
    files: list[Path] = []
    directory = root / ".github" / "workflows"
    if directory.is_dir():
        files += [p for p in directory.iterdir() if p.suffix in (".yml", ".yaml")]
    for extra in extra_dirs or []:
        base = Path(extra)
        files += [p for p in base.rglob("*")
                  if p.is_file() and re.search(r"\.ya?ml(\.disabled)?$", p.name)]
    findings = []
    files = sorted(set(files))
    for path in files:
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        try:
            rel = path.resolve().relative_to(root.resolve()).as_posix()
        except ValueError:
            rel = path.as_posix()
        findings += scan_workflow(text, rel)
    return findings, len(files)
