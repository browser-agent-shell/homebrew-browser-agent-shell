class BrowserAgentShell < Formula
  desc "Local daemon and native messaging host for the browser-agent-shell extension"
  homepage "https://github.com/browser-agent-shell/browser-agent-shell"
  url "https://github.com/browser-agent-shell/browser-agent-shell/archive/refs/tags/v0.1.1.tar.gz"
  sha256 "84644ebeebe46efde15a93d67f71d15cabd4b0adabedc197e09869ac531fa201"
  license "AGPL-3.0-only"

  depends_on "node"

  def install
    # Only what the daemon and the host registration need. The extension itself is
    # not installed here: it comes from the Chrome Web Store, and Homebrew has no
    # business writing into a browser profile.
    #
    # `scripts/` is included because install-host.mjs imports the extension id
    # derivation from scripts/stable-profile.mjs, so that rule has one home.
    %w[daemon shared extension scripts package.json].each do |dir|
      libexec.install dir
    end

    node = formula_opt_bin("node")/"node"

    # Chrome launches a native messaging host with the minimal PATH that launchd
    # gives a GUI app (/usr/bin:/bin:/usr/sbin:/sbin), not the PATH of a shell. A
    # `#!/usr/bin/env node` script therefore dies instantly with "Native host has
    # exited" whenever node comes from nvm. Naming the interpreter absolutely is the
    # entire reason this launcher exists.
    (libexec/"native-host.sh").write <<~SH
      #!/bin/sh
      exec "#{node}" "#{libexec}/daemon/native-host.mjs" "$@"
    SH
    chmod 0755, libexec/"native-host.sh"

    (bin/"browser-agent-shell").write <<~SH
      #!/bin/sh
      exec "#{node}" "#{libexec}/daemon/mcp/server.mjs" "$@"
    SH

    # Registration is a separate command, not something install does silently: it
    # writes into each browser's NativeMessagingHosts folder, and the person should
    # be able to see that happen once.
    (bin/"browser-agent-shell-setup").write <<~SH
      #!/bin/sh
      set -eu
      HOST="#{libexec}/native-host.sh"
      case "${1:-}" in
        --help|-h)
          echo "usage: browser-agent-shell-setup [--dry-run|--uninstall]"
          echo ""
          echo "Registers the native messaging host so the browser-agent-shell"
          echo "extension can start the local daemon. Restart Chrome afterwards."
          exit 0
          ;;
        --uninstall)
          exec "#{node}" "#{libexec}/extension/src/install-host.mjs" --uninstall
          ;;
        --dry-run)
          exec "#{node}" "#{libexec}/extension/src/install-host.mjs" "--host=$HOST" --dry-run
          ;;
        "")
          exec "#{node}" "#{libexec}/extension/src/install-host.mjs" "--host=$HOST"
          ;;
        *)
          echo "unknown argument: $1" >&2
          exit 2
          ;;
      esac
    SH
  end

  def caveats
    <<~EOS
      Two steps are left, both of them on purpose:

        browser-agent-shell-setup      # registers the native messaging host
        claude mcp add browser-agent-shell -s user -- browser-agent-shell

      Then restart Chrome and open the extension's side panel. You do not start the
      daemon yourself: the native host and each MCP client start it when nothing is
      running. `browser-agent-shell --serve` runs it in a terminal to watch it.

      Upgrading from 0.0.x: stop the old daemon once (or log out and back in).
      Clients from 0.1.0 check the daemon's proof of the pairing secret, and an
      older daemon does not send one.

      What the setup step writes:
        - one JSON manifest per browser, in each NativeMessagingHosts folder
        - nothing else; the launcher it points at is already in the prefix

      `browser-agent-shell-setup --dry-run` prints those paths without writing.
      `browser-agent-shell-setup --uninstall` removes them.

      The pairing secret is not created here. The daemon writes it on first start,
      into ~/.browser-agent-shell/session.json (mode 0600), and the native host hands
      it to the extension over the messaging channel.

      The extension itself comes from the GitHub releases of
      browser-agent-shell/browser-agent-shell (Load unpacked in chrome://extensions).
    EOS
  end

  test do
    # Neither binary takes --help in a way that exits: one blocks on stdin speaking
    # native messaging framing, the other on stdio MCP. So the test proves the files
    # are in place and that node can load the daemon's modules from the prefix,
    # which is what a broken install fails at.
    assert_predicate bin/"browser-agent-shell", :executable?
    assert_predicate bin/"browser-agent-shell-setup", :executable?
    assert_predicate libexec/"native-host.sh", :executable?

    node = formula_opt_bin("node")/"node"
    session_probe = "import('#{libexec}/daemon/session.mjs')" \
                    ".then((m) => process.exit(typeof m.writeSession === 'function' ? 0 : 1))"
    host_probe = "import('#{libexec}/extension/src/install-host.mjs')" \
                 ".then((m) => process.exit(m.HOST_NAME === 'com.browser_agent_shell' ? 0 : 1))"
    system node, "-e", session_probe
    system node, "-e", host_probe
    system bin/"browser-agent-shell-setup", "--help"
  end
end
