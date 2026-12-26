"""Adds the home and security pages, with tool versions read from toolkit_info.json."""

import json
from pathlib import Path

from mkdocs.structure.files import File

ROOT = Path(__file__).resolve().parent.parent

# Key in toolkit_info.json: (name, icon, guide)
TOOLS = {
    "terraform": ("Terraform", "simple/terraform", "terraform"),
    "ansible": ("Ansible", "simple/ansible", "ansible"),
    "kubectl": ("kubectl", "simple/kubernetes", "kubectl"),
    "helm": ("Helm", "simple/helm", "helm"),
    "awscli": ("AWS CLI", "fontawesome/brands/aws", "awscli"),
    "azurecli": ("Azure CLI", "material/microsoft-azure", "azurecli"),
    "gcloudcli": ("Google Cloud CLI", "simple/googlecloud", "gcloudcli"),
    "githubcli": ("GitHub CLI", "simple/github", "githubcli"),
    "pwsh": ("PowerShell", "material/powershell", "powershell"),
    "python3": ("Python", "simple/python", "python"),
}

HOME = """---
template: home.html
title: Your DevOps tools in one container
hide: [navigation, toc, footer]
---
"""


def on_files(files, config):
    files.append(File.generated(config, "index.md", content=HOME))
    security = (ROOT / "SECURITY.md").read_text().replace("](./", f"]({config.repo_url}/blob/main/")
    files.append(File.generated(config, "security.md", content=security))
    return files


def on_env(env, config, files):
    versions = json.loads((ROOT / "toolkit_info.json").read_text())
    # A new tool without an entry above stops the site from publishing an incomplete list
    env.globals["tools"] = [(*TOOLS[key], version) for key, version in versions.items()]
    return env
