# Use the toolkit for daily work

Start the toolkit once and come back to it every day. Your logins, settings, shell history and extra tools are kept on your computer, so a crash, a restart or a new image version does not lose them.

## Start

You need Docker with Compose. Get the two files, then set the folder with your code in `.env`:

```bash
mkdir -p ~/devops-toolkit && cd ~/devops-toolkit
curl -fsSLO https://raw.githubusercontent.com/tungbq/devops-toolkit/main/compose.yaml
curl -fsSL https://raw.githubusercontent.com/tungbq/devops-toolkit/main/.env.example -o .env
nano .env

mkdir -p -m 700 ~/.dtc   # your saved folder, it will hold logins
docker compose up -d
```

Open a shell, as many as you like:

```bash
docker exec -it devops-toolkit bash
```

A short alias for your computer:

```bash
echo "alias dtk='docker exec -it devops-toolkit bash'" >> ~/.bashrc
```

Your code is in `/work`. Closing the terminal does not stop the container.

## Add the daily tools

Some tools are not in the image, to keep it smaller and its security scan strict. Install them once, inside the toolkit:

```bash
mise install          # all of them, or only some: mise install k9s stern
```

| For | Tools |
| --- | --- |
| Kubernetes | `k9s`, `kubectx`, `kubens`, `stern`, `argocd`, `kubeconform` |
| Infrastructure as code | OpenTofu (`tofu`), `tflint`, `terraform-docs`, `ansible-lint` |
| Azure | `azcopy`, `sqlcmd` |
| Security and checks | `trivy`, `gitleaks`, `sops`, `age`, `actionlint`, `pre-commit` |
| Load testing | `k6` |
| Python | `uv` |

Versions are fixed in [`daily-tools/config.toml`](https://github.com/tungbq/devops-toolkit/blob/main/daily-tools/config.toml) and every download is checked. They stay in your saved folder, so a new container has them at once.

> Some of these tools were built with older Go versions, and security scanners report known problems in them. That is why they are not in the image. Install only what you use.

### More tools, or another version

[mise](https://mise.jdx.dev) knows many more tools. Find and add one for yourself:

```bash
mise search gitlab
mise use -g glab
```

One project needs an older Terraform? Run this in its folder. Other folders keep the normal version:

```bash
mise use terraform@1.9.8
```

Commit the `mise.toml` it creates, then your team gets the same version. When you open a project from someone else, read its `mise.toml` before you run `mise trust`.

## What is saved

| Saved in `~/.dtc` | Not saved |
| --- | --- |
| Logins and settings: Azure, AWS, Google Cloud, GitHub, Docker, kubectl, Helm, Ansible, Terraform, Git, SSH | Running programs and `tmux` sessions |
| Shell history, written after every command | Packages added with `apt` or `pip` |
| Tools installed with mise | Other files in `/root` and `/tmp` |
| Your aliases: any `*.sh` file in `~/.dtc/.config/toolkit/` | |

Your code in `/work` is the normal folder on your computer.

## When something goes wrong

| Problem | What to do |
| --- | --- |
| The container crashed, or the computer restarted | Nothing, it starts again by itself. Open a new shell. |
| You stopped it | `docker compose start` |
| The container is broken | `docker compose up -d --force-recreate` |
| A new version has a problem | Set an older `TOOLKIT_VERSION` in `.env`, then `docker compose up -d` |
| New computer | Restore a backup of `~/.dtc`, then start |

A Terraform run stops when the container stops. Use a remote state with locking, and check the state before you run it again.

## Update

```bash
docker compose pull
docker compose up -d
```

Then run `mise install` in the toolkit if the tool list changed.

## Backup

```bash
sudo tar -czf toolkit-backup.tar.gz --exclude=.local/share/mise -C ~ .dtc   # save
sudo tar -xzf toolkit-backup.tar.gz -C ~                                    # restore
```

Extra tools are left out because `mise install` brings them back. Encrypt the file: it contains your logins.

## Keep it safe

- `~/.dtc` holds real logins. Do not share it or put it in Git.
- The container runs as root and can change everything in the folders you mount. Mount your code folder, not your whole home folder.
- On Linux, new files in `/work` belong to root. Take them back with `sudo chown -R "$USER" <folder>`.
- `docker` is not included. Giving a container access to Docker gives it full control of your computer.
