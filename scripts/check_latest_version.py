import requests
import re
import json
import argparse
import sys

class VersionParser:
    def __init__(self):
        self.url = None
        self.version = None

    def fetch_html(self, url):
        try:
            response = requests.get(url)
            response.raise_for_status()
            return response.text
        except requests.exceptions.RequestException as e:
            raise Exception(f"Error fetching HTML from {url}: {e}")

    def do_http_request(self, url):
        try:
            response = requests.get(url)
            response.raise_for_status()
            return response.json()
        except requests.exceptions.RequestException as e:
            raise Exception(f"Error fetching data from {url}: {e}")

    def check_version(self, name, url, pattern):
        latest_version = None
        text = self.fetch_html(url)
        match = re.search(pattern, text)

        if match:
            latest_version = match.group(1)
            print(f"Latest version of {name}: {latest_version}")
        else:
            raise Exception(f"Version number not found for {name}.")
        
        return latest_version

    def newest_in_track(self, name, candidates, track):
        # Stay on one release line: newer majors/minors can break the image
        # or users' scripts, so moving lines is a deliberate manual change.
        matching = [v for v in candidates if re.fullmatch(re.escape(track) + r"(\.\d+)+", v)]
        if not matching:
            raise Exception(f"No {track}.x release found for {name}.")
        latest_version = max(matching, key=lambda v: tuple(map(int, v.split("."))))
        print(f"Latest version of {name}: {latest_version}")
        return latest_version

    def check_ansible_version(self):
        # ansible-core 2.22+ needs Python 3.13; Ubuntu 24.04 ships 3.12.
        req = self.do_http_request("https://pypi.org/pypi/ansible-core/json")
        return self.newest_in_track("Ansible", req["releases"], "2.21")

    def check_helm_version(self):
        # Helm 4 has breaking changes; stay on Helm 3.
        req = self.do_http_request("https://api.github.com/repos/helm/helm/releases?per_page=100")
        tags = [r["tag_name"].lstrip("v") for r in req if not r["prerelease"]]
        return self.newest_in_track("Helm", tags, "3")

    def check_python_version(self):
        # Specifying the Python version for installation via apt (saves time and reduces image size). Refer to issue #104.
        # Manual updates are needed here since this tracks whatever Python version ships
        # in the pinned Ubuntu base image's apt repos (3.12 on Ubuntu:24.04).
        python_version = "3.12"
        return python_version

    def check_kubectl_version(self):
        pattern = r'v(\d+\.\d+\.\d+)'
        return self.check_version("kubectl", "https://dl.k8s.io/release/stable.txt", pattern)

    def check_awscli_version(self):
        version_pattern = re.compile(r'\b(\d+\.\d+\.\d+)\b')
        return self.check_version("awscli", "https://raw.githubusercontent.com/aws/aws-cli/v2/CHANGELOG.rst", version_pattern)

    def check_gcloud_version(self):
        # Google Cloud CLI isn't distributed via GitHub releases; its rapid-channel
        # manifest is the canonical source gcloud itself uses to check for updates.
        req = self.do_http_request("https://dl.google.com/dl/cloudsdk/channels/rapid/components-2.json")
        latest_version = req["version"]
        print(f"Latest version of Google Cloud CLI: {latest_version}")
        return latest_version

    def check_github_release_version(self, name, repo, tag_prefix="v"):
        print(f"Checking {name} version from repo {repo} using tag prefix: {tag_prefix}")
        latest_version = None
        req = self.do_http_request(f"https://api.github.com/repos/{repo}/releases/latest")
        latest_tag_name = req["tag_name"]

        latest_version =  latest_tag_name.split(tag_prefix)[1]
        print(f"Latest version of {name}: {latest_version}")
        return latest_version

def main(output_file):
    versions = {}
    version_parser = VersionParser()

    try:
        # Python
        python_version = version_parser.check_python_version()
        versions["python3"] = python_version

        # Ansible
        ansible_version = version_parser.check_ansible_version()
        versions["ansible"] = ansible_version

        # Terraform
        terraform_version = version_parser.check_github_release_version("Terraform", "hashicorp/terraform")
        versions["terraform"] = terraform_version

        # Kubectl
        kubectl_version = version_parser.check_kubectl_version()
        versions["kubectl"] = kubectl_version

        # Helm
        helm_version = version_parser.check_helm_version()
        versions["helm"] = helm_version

        # GitHub CLI
        githubcli_version = version_parser.check_github_release_version("GitHub CLI", "cli/cli")
        versions["githubcli"] = githubcli_version

        # Awscli
        awscli_version = version_parser.check_awscli_version()
        versions["awscli"] = awscli_version

        # AZ CLi
        azcli_version = version_parser.check_github_release_version("Azure CLI", "Azure/azure-cli", "azure-cli-")
        versions["azurecli"] = azcli_version

        # Google Cloud CLI
        gcloud_version = version_parser.check_gcloud_version()
        versions["gcloudcli"] = gcloud_version

        # PowerShell Core
        pwsh_version = version_parser.check_github_release_version("PowerShell", "PowerShell/PowerShell", "v")
        versions["pwsh"] = pwsh_version

        # yq
        versions["yq"] = version_parser.check_github_release_version("yq", "mikefarah/yq")

        # kubelogin
        versions["kubelogin"] = version_parser.check_github_release_version("kubelogin", "Azure/kubelogin")

        # mise
        versions["mise"] = version_parser.check_github_release_version("mise", "jdx/mise")

        # Summary
        print("Summary:")
        print(versions)

        ## TODO: implement auto workflow
        # Write version data to the specified output file
        with open(output_file, 'w') as json_file:
            json.dump(versions, json_file, indent=2)
        print(f"Version data written to '{output_file}'")
    except Exception as e:
        # Exit non-zero so the workflow fails instead of reporting "no updates"
        sys.exit(f"An error occurred: {e}")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Parse toolkit versions and write to a JSON file.")
    parser.add_argument("output_file", help="Path to the output JSON file")

    args = parser.parse_args()
    main(args.output_file)