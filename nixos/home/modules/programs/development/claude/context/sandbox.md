## Sandbox

This session runs inside a bubblewrap sandbox. The filesystem is visible, but credential
paths are masked: ~/.ssh, the SSH agent socket, ~/.config/gh, ~/.config/glab-cli,
~/.kube, ~/.aws, ~/.docker, cloud CLI configs and keyrings. Consequences:

- Git over SSH cannot authenticate, so `git push`, `git pull` and `git fetch` against SSH
  remotes fail. Do not try to work around it; ask the user to run them.
- Signed commits work: GPG signing goes through the host gpg-agent, which holds the keys.
  If the passphrase is not cached, a pinentry window opens on the host desktop; tell the
  user to type it there and never ask for the passphrase in chat.
- gh, glab, kubectl, aws and docker find no credentials.
- PID, IPC and UTS namespaces are private, so host processes are invisible.
- xdg-open and $BROWSER hand URLs and files to the desktop portal, which opens them in the
  host session with the user's real browser profile.
- The session bus is a filtered proxy that passes only desktop notifications and the
  portal's OpenURI. `busctl --user`, `systemctl --user`, the keyring and every other
  session service are unreachable; ask the user to run commands that need them.
