# Second Brain Remote Bootstrap

This repo contains the safe remote-side bootstrap for the AI second brain vault.

It installs the controller Mac's public SSH key into the remote machine's `authorized_keys`, creates the export folder used by the importer, and validates the expected Codex and Claude Code locations.

Run this on the remote dev machine:

```sh
curl -fsSL https://raw.githubusercontent.com/danabrams/second-brain-remote-bootstrap/main/remote-setup.sh | bash
```

If macOS Remote Login is not enabled and you want the script to enable it:

```sh
curl -fsSL https://raw.githubusercontent.com/danabrams/second-brain-remote-bootstrap/main/remote-setup.sh | bash -s -- --enable-remote-login
```

The private SSH key is not in this repo.

