# Homebrew tap for chrome-agent-shell

The daemon that drives the [chrome-agent-shell](https://github.com/chrome-agent-shell/chrome-agent-shell)
extension. The extension itself comes from the Chrome Web Store; this installs the
part that has to live on your machine, because a browser extension cannot install
software by itself and never will be able to.

## Install

```sh
brew tap chrome-agent-shell/chrome-agent-shell
brew install chrome-agent-shell
chrome-agent-shell-setup      # registers the native messaging host
chrome-agent-shell            # starts the daemon; leave it running
```

Restart Chrome after `chrome-agent-shell-setup`, then open the extension's side
panel. It changes from "No agent connected" to "Agent connected" on its own.

## What gets installed, and what does not

Installed by Homebrew:

- `chrome-agent-shell`, the daemon
- `chrome-agent-shell-setup`, which registers the native messaging host
- the daemon source and the extension source that it serves, in the Homebrew prefix

Not installed:

- the extension, which comes from the Chrome Web Store
- any modification to your Chrome profile
- the pairing secret. The daemon writes it on first start, into
  `~/.chrome-agent-shell/session.json` with mode 0600, and the native host hands it
  to the extension over the messaging channel.

`chrome-agent-shell-setup --dry-run` prints every path it would write, without
writing. `chrome-agent-shell-setup --uninstall` removes them.

## Why the setup step exists

Chrome only launches a local program for an extension through a native messaging
host, which is a JSON manifest in a folder Chrome owns plus an executable it can
run. Writing those files is a privileged operation on purpose: if an extension
could do it silently, any extension could install anything. So it is one command
you run once, and it prints what it did.

## Uninstall

```sh
chrome-agent-shell-setup --uninstall
brew uninstall chrome-agent-shell
rm -rf ~/.chrome-agent-shell      # removes the pairing secret and the session file
```
