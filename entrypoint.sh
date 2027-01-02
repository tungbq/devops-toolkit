#!/bin/bash

# 'dtc' stands for devops toolkit configuration. Everything that must survive a
# restart, a crash or a new image version lives here, on the host.
STATE_DIR=/dtc

# Folders and files in /root that hold logins, settings, history and extra tools
STATE_FOLDERS=(.ansible .aws .azure .config .docker .kube .local/share .local/state .ssh .terraform.d)
STATE_FILES=(.bash_history .gitconfig)

# True when the user mounted something at this path, or inside it
is_mounted() {
  awk -v path="$1" '$5 == path || index($5, path "/") == 1 { found = 1 } END { exit !found }' /proc/self/mountinfo
}

# Replace /root/<name> with a link to the saved copy
link_to_state() {
  local saved="$STATE_DIR/$1" home="/root/$1"

  # A mount like "-v ~/.ssh:/root/.ssh" wins over the saved copy
  if is_mounted "$home"; then
    return
  fi

  # Keep files that came with the image, but never overwrite saved ones
  if [ -d "$home" ] && [ ! -L "$home" ]; then
    if ! cp -an "$home/." "$saved/"; then
      echo "Cannot write to $saved, so $home will not be saved" >&2
      return
    fi
    rm -rf "$home"
  fi

  mkdir -p "$(dirname "$home")"
  # -n matters on a restart: without it the new link lands inside the saved folder
  ln -sfn "$saved" "$home"
}

if [ -d "$STATE_DIR" ]; then
  for folder in "${STATE_FOLDERS[@]}"; do
    mkdir -p "$STATE_DIR/$folder"

    # Older versions left a link inside the folder that points back to the folder
    loop="$STATE_DIR/$folder/$(basename "$folder")"
    if [ -L "$loop" ] && [ "$(readlink "$loop")" = "$STATE_DIR/$folder" ]; then
      rm "$loop"
    fi

    link_to_state "$folder"
  done
  chmod 700 "$STATE_DIR/.ssh"

  for file in "${STATE_FILES[@]}"; do
    # Docker creates a folder when a mounted file is missing on the host, leave that alone
    [ -e "$STATE_DIR/$file" ] || touch "$STATE_DIR/$file"
    link_to_state "$file"
  done
  # stderr keeps the output of "docker run ... terraform output" clean
  echo "Settings, logins and history are saved in $STATE_DIR" >&2
else
  echo "Nothing is saved: start with -v \$HOME/.dtc:$STATE_DIR to keep settings and logins" >&2
fi

# Execute the provided command
exec "$@"
