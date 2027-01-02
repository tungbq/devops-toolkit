"""Adds the home and security pages, with tool versions read from toolkit_info.json."""

import json
from pathlib import Path

from mkdocs.structure.files import File

ROOT = Path(__file__).resolve().parent.parent

# Key in toolkit_info.json: (name, icon, guide in docs/usage or a link)
TOOLS = {
    "terraform": ("Terraform", "simple/terraform", "terraform_usage.md"),
    "ansible": ("Ansible", "simple/ansible", "ansible_usage.md"),
    "kubectl": ("kubectl", "simple/kubernetes", "kubectl_usage.md"),
    "helm": ("Helm", "simple/helm", "helm_usage.md"),
    "awscli": ("AWS CLI", "fontawesome/brands/aws", "awscli_usage.md"),
    "azurecli": ("Azure CLI", "material/microsoft-azure", "azurecli_usage.md"),
    "gcloudcli": ("Google Cloud CLI", "simple/googlecloud", "gcloudcli_usage.md"),
    "githubcli": ("GitHub CLI", "simple/github", "githubcli_usage.md"),
    "pwsh": ("PowerShell", "material/powershell", "powershell_usage.md"),
    "python3": ("Python", "simple/python", "python_usage.md"),
    "yq": ("yq", "material/code-braces", "https://mikefarah.gitbook.io/yq/"),
    "kubelogin": ("kubelogin", "material/login", "https://azure.github.io/kubelogin/"),
    "mise": ("mise", "material/toolbox-outline", "daily_work.md"),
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
