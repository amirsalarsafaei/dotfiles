- The home directory is a tmpfs (`--sandbox-fs`): only the working directory, the Claude
  config directory and a few allowlisted paths (~/.cache, git config, ~/.local/share) exist
  under $HOME.
