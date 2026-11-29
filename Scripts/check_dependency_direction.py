from pathlib import Path
import re
import sys

ALLOWED_IMPORTS = {
    "Core": {"Foundation", "Combine", "Network"},
    "Domain": {"Foundation"},
    "Application": {"Foundation", "Combine"},
    "Persistence": {"Foundation"},
    "Presentation": {"Foundation", "Combine", "SwiftUI", "UIKit"},
    "App": {"Foundation", "Combine", "SwiftUI", "UIKit"},
}


def layer_for(relative_path):
    value = relative_path.as_posix()
    if value.startswith("Core/"):
        return "Core"
    if value.startswith("Domain/"):
        return "Domain"
    if value.startswith("Application/"):
        return "Application"
    if value.startswith("Persistence/"):
        return "Persistence"
    if value.startswith("Presentation/"):
        return "Presentation"
    if value in ("AppContainer.swift", "CamryDiagApp.swift"):
        return "App"
    return None


def find_violations(relative_path, source):
    layer = layer_for(relative_path)
    if layer is None:
        return []
    allowed = ALLOWED_IMPORTS[layer]
    issues = []
    for number, line in enumerate(source.splitlines(), 1):
        match = re.match(r"^\s*import\s+([A-Za-z_][A-Za-z0-9_]*)", line)
        if match is None:
            continue
        module = match.group(1)
        if module not in allowed:
            issues.append(
                f"{relative_path.as_posix()}:{number}: import {module} is not allowed for layer {layer}"
            )
    return issues


def main():
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("CamryDiag")
    if not root.is_dir():
        print(f"Dependency direction check failed: missing source root {root}", file=sys.stderr)
        return 1

    issues = []
    files_checked = 0
    for path in sorted(root.rglob("*.swift")):
        relative_path = path.relative_to(root)
        if layer_for(relative_path) is None:
            continue
        files_checked += 1
        issues.extend(find_violations(relative_path, path.read_text(encoding="utf-8")))

    synthetic = find_violations(
        Path("Domain/ForbiddenImport.swift"),
        "import Foundation\nimport Presentation\n",
    )
    if not synthetic:
        print("Dependency direction self-test failed: synthetic forbidden import was accepted", file=sys.stderr)
        return 1

    if issues:
        for issue in issues:
            print(issue, file=sys.stderr)
        print(f"Dependency direction check failed: {len(issues)} violation(s)", file=sys.stderr)
        return 1

    print(f"Dependency direction OK: {files_checked} source files, negative self-test passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
