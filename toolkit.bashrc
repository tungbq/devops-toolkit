# Settings for interactive shells in the toolkit, loaded by /root/.bashrc

# Write every command to the history at once, so a crash does not lose it
PROMPT_COMMAND="history -a${PROMPT_COMMAND:+; $PROMPT_COMMAND}"
HISTSIZE=50000
HISTFILESIZE=100000

[ -f /usr/share/bash-completion/bash_completion ] && . /usr/share/bash-completion/bash_completion
. <(kubectl completion bash)
. <(helm completion bash)
complete -C /usr/local/bin/terraform terraform
complete -C /usr/local/bin/aws_completer aws
alias k=kubectl
complete -o default -F __start_kubectl k

# Your own aliases and settings: any *.sh file in this saved folder
for file in "$HOME"/.config/toolkit/*.sh; do
  [ -r "$file" ] && . "$file"
done
unset file
