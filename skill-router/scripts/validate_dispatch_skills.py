"""Validate dispatch policies and their Codex projections, without installing them."""
import argparse
from pathlib import Path
import subprocess
import sys
import tempfile

import yaml


class UniqueKeys(yaml.SafeLoader):
    def construct_mapping(self, node, deep=False):
        mapping = super().construct_mapping(node, deep)
        if len(mapping) != len(node.value):
            raise ValueError("duplicate YAML key")
        return mapping


def read_mapping(text):
    data = yaml.load(text, Loader=UniqueKeys)
    if not isinstance(data, dict):
        raise ValueError("expected a YAML mapping")
    return data


def check_scratch(base, scratch):
    scratch = scratch.resolve(strict=True)
    if not scratch.is_dir():
        raise ValueError("scratch must be an existing directory")
    protected = [base, *(Path.home() / d / "skills" for d in
                         (".codex", ".claude", ".agents", ".cc-switch"))]
    for root in protected:
        root = root.resolve()
        if scratch == root or root in scratch.parents:
            raise ValueError("scratch must be outside skill directories")
    if any((parent / "SKILL.md").exists() for parent in (scratch, *scratch.parents)):
        raise ValueError("scratch cannot be inside a skill")
    return scratch


def project(name, source, settings):
    first, sep, rest = source.partition("\n")
    header, end, body = rest.partition("\n---\n")
    if first != "---" or not sep or not end or not body.strip():
        raise ValueError("missing frontmatter or body")
    fields = read_mapping(header)
    description = fields.get("description")
    if fields.get("name") != name or not isinstance(description, str) or not description.strip():
        raise ValueError("unexpected name or missing description")
    if fields.get("metadata") != {"version": "4.2.2"}:
        raise ValueError("version mismatch")
    if name == "orchestrate":
        if fields.pop("disable-model-invocation", None) is not True:
            raise ValueError("orchestrate must require manual invocation")
    elif name == "implement-worker":
        if "disable-model-invocation" in fields:
            raise ValueError("implement-worker must omit the manual invocation flag")
    else:
        raise ValueError("unknown dispatch skill")
    implicit = name == "implement-worker"
    config = read_mapping(settings)
    policy = config.get("policy")
    if not isinstance(policy, dict) or policy.get("allow_implicit_invocation") is not implicit:
        raise ValueError("unexpected implicit invocation policy for " + name)
    interface = config.get("interface")
    if not isinstance(interface, dict):
        raise ValueError("missing interface")
    title = interface.get("display_name")
    short = interface.get("short_description")
    if not isinstance(title, str) or not title.strip():
        raise ValueError("invalid display name")
    if not isinstance(short, str) or not 25 <= len(short.strip()) <= 64:
        raise ValueError("invalid short description")
    projected = yaml.safe_dump(fields, allow_unicode=True, sort_keys=False)
    if read_mapping(projected) != fields:
        raise ValueError("projection changed the standard fields")
    return "---\n" + projected + "---\n" + body


def validate(root, name, scratch):
    scratch = check_scratch(root, scratch)
    folder = root / name
    source = (folder / "SKILL.md").read_text(encoding="utf-8")
    settings = (folder / "agents/openai.yaml").read_text(encoding="utf-8")
    projected = project(name, source, settings)
    validator = Path.home() / ".codex/skills/.system/skill-creator/scripts/quick_validate.py"
    with tempfile.TemporaryDirectory(dir=scratch, prefix="validate-") as tmp:
        candidate = Path(tmp) / name
        (candidate / "agents").mkdir(parents=True)
        (candidate / "agents/openai.yaml").write_text(settings, encoding="utf-8")
        (candidate / "SKILL.md").write_text(projected, encoding="utf-8")
        subprocess.run([sys.executable, "-B", "-X", "utf8", str(validator), str(candidate)],
                       check=True)
    print(name, "PASS: invocation policy + Codex projection", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--scratch", type=Path, required=True)
    args = parser.parse_args()
    base = Path(__file__).resolve().parents[2]
    for skill in ("orchestrate", "implement-worker"):
        validate(base, skill, args.scratch.resolve(strict=True))
