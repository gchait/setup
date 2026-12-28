# Repo-specific notes

## Real shell per distro governs what syntax is legal

Never infer a distro's dialect from its family: Debian-based is not always dash. The
Justfile's `build` recipe assigns each distro `dash_header` or `bash_header` to match
its real `/bin/sh`; read it there rather than guessing. A shared fragment must satisfy
the most restrictive dialect among the distros the recipe joins it into (that recipe
also shows which those are), so anything a dash distro joins gets no arrays, no
`${var/search/replace}` and no `[[ ]]`. The generated `prepare.sh` shebangs exist so
shellcheck detects the right dialect; the invocation ignores them.

## shellcheck gotchas

- The scripts are kept clean under `shellcheck -o all`, so a disable for an optional
  check such as SC2312 or SC2292 is live even when a default run is quiet. Check the
  generated `prepare.sh` files, and each fragment with an explicit `-s` naming the
  strictest shell it is joined into.
- Never put `# shellcheck shell=` inside a fragment file. It overrides the dialect for
  the rest of the whole joined file from that point on, not just the fragment, and
  falsely flags a later bash-dialect fragment's valid arrays.
- A variable that "appears unused" or "is referenced but not assigned" when it is
  defined in one fragment and used in another is an artifact of the `awk`-text-join
  build: fragments are concatenated, never `source`d, so shellcheck never sees them
  joined. Disable at the site; don't add a `source` call just to fix this.

## shfmt

Format with `shfmt -l -w -i 2 -sr .` (2-space indent, space after redirects). It is
required style; run it after editing any `.sh` file. It will rejoin a long single-quoted
string split across lines via `'...'\` + `'...'` back onto one line, so don't bother
with that trick.

## zsh completion

`.common.zsh` runs `compinit`, so a `.zshrc` that extends `fpath` must do it before
sourcing that file: completions added later silently don't load. Inside `.common.zsh`,
`compinit` stays after `bindkey -e`, or its key bindings land in the vi keymap that an
inherited `EDITOR=vim` selects.

## Package-list wrapping

`shfmt` only fixes indentation and redirect spacing. It does not rewrap the long
space-separated package lists (`APT_PKGS`, `DNF_PKGS`, `PKGS`). When adding or removing
a token, rewrap the whole block, not just the line it landed on: one token can shift the
optimal balance for every line in the block. The rule: preserve the list's existing
ASCII sort order, keep every line within 88 chars, and, using the fewest lines that
constraint allows, pick the wrapping that minimizes the gap between the longest and
shortest line.

## Install method constraints are hard rules, not preferences

- No `curl | bash` installer scripts, ever. This governs how the scripts install tools,
  not the repo's own bootstrap entry point.
- No snap, no zip/tar.gz archives (tar.gz counts as an archive too).
- No new helper mechanism in a `distro.sh` beyond what it already has. An existing
  helper can be extended with more tools, but don't add an equivalent mechanism to a
  `distro.sh` that never had one, even to match another distro's toolchain.
- A tool whose release asset filename is version-pinned (no stable "latest" URL) gets
  skipped entirely, not fixed with a runtime version-resolution step, unless the vendor
  has an apt/dnf repo that supports pinning a version in the repo path itself, which
  reuses the same repo-plus-keyring pattern already used elsewhere in `system_setup`.
- Don't add a vendor repo or extra complexity just to get a newer version when the
  distro's native package already works: freshness alone is never the justification.
- Before adding a package to any distro's manifest, verify it exists across that
  distro's entire declared supported version range (see its `README.md`), not just
  whatever release happens to be on the test machine, since package availability can
  genuinely differ between releases of the same distro. The same caution applies to any
  vendor repo: verify the actual repo/package content for the release in question, not
  just that the URL returns 200: a missing path can still resolve to an empty or wrong
  repo.

## Settled package decisions

Each was checked against the real repos across the supported range. Re-check only the
package in question, and only on its trigger.

| Decision                                       | Reason                                                                     | Re-check when                    |
| ---------------------------------------------- | -------------------------------------------------------------------------- | -------------------------------- |
| No `claude-code` on Fedora                     | Its DNF repo publishes no `.repo` file for `__add_dnf_repo`                | A `.repo` file is published      |
| No `awscli` or `tokei` on Ubuntu               | Ubuntu 24.04 doesn't package them                                          | 24.04 leaves the supported range |
| `mongodb-mongosh` on Debian only               | MongoDB's Ubuntu repo lacks it for 26.04; pinning a codename is rejected   | Before adding it to Ubuntu       |
| HashiCorp, Helm and Kubernetes apt repos       | Ubuntu's own repos have none of `packer`, `terraform`, `helm` or `kubectl` | One of those tools is dropped    |
| Ubuntu stays Ubuntu, not Debian with backports | Backports had nothing for `APT_PKGS`, and Ubuntu was newer or equal        | Never for freshness alone        |

## `__add_apt_repo` has no idempotency guard on purpose

It re-fetches and re-writes the GPG keyring on every run. Skipping that when the keyring
already exists breaks as soon as a vendor rotates its signing key: the stale keyring
fails verification and the install dies. Do not add an `[ -f "${keyring}" ] ||` guard.

## Bare-metal distros don't get live container testing by default

A distro provisioned on real hardware rather than WSL can't be exercised with a
straightforward `docker run` the way a WSL guest can. One that isn't a work machine is
also out of scope for cross-distro package-parity comparisons, though it still gets
general maintenance and bugfixes. For a real behavioral change to a bare-metal distro,
don't settle for reasoning about an isolated snippet. Extract the actual function body,
mock the package manager and `sudo` as shell functions, and run it for real in a base
container matching that distro's package family, for both the empty- and
non-empty-result cases where relevant.

## EndeavourOS runs on a kernel the script replaces

On a fresh install the script's system upgrade swaps out the running kernel and deletes
its modules, so nothing after it can load a module or target the running kernel. Enable
module-dependent services for the next boot instead of starting them, and rebuild
initrds with `reinstall-kernels`, which covers every installed kernel and writes the
images systemd-boot actually loads.

## Local agent context window

Claude Code raises a `CLAUDE_CODE_AUTO_COMPACT_WINDOW` below 100k to 100k, so the
EndeavourOS Ollama agent caps its context with `CLAUDE_CODE_MAX_CONTEXT_TOKENS`, which
also sets the window of a model ID Claude Code doesn't recognize. Compaction then starts
at about the window minus the reply reserve (`CLAUDE_CODE_MAX_OUTPUT_TOKENS`, at most
20k) minus 3k; `CLAUDE_AUTOCOMPACT_PCT_OVERRIDE` doesn't move it.

| Setting                                                             | Why                                                                     |
| ------------------------------------------------------------------- | ----------------------------------------------------------------------- |
| `CLAUDE_CODE_MAX_OUTPUT_TOKENS`                                     | A smaller reply reserve leaves room before compaction                   |
| `CLAUDE_CODE_DISABLE_TERMINAL_TITLE`                                | Stops the title requests that evict Ollama's prompt cache               |
| Denied `Agent`, `Workflow`, `ListAgents`, `ReportFindings`, `Skill` | Halves the fixed prompt; subagents would each need another full context |

## Config file key order

Where an app doesn't care about key order, keys within a group (a namespace, a JSON
object or an INI section) go false, true, numbers ascending, strings, arrays, then
objects. `$` schema keys stay first, and VS Code's `[language]` override blocks stay
last. Files an app writes itself, such as KDE's, keep the app's own order.

## VS Code formatters

Prettier is the default formatter. A language gets its own `editor.defaultFormatter`
only when an installed extension really formats it and leaves the existing files
unchanged, because format-on-save rewrites every file it opens.

- Java has none on purpose. Prettier's bundled build has no Java parser, and Red Hat's
  Eclipse formatter can't produce Google style (Google no longer publishes an Eclipse
  profile for it). Java is formatted with the `google-java-format --aosp` CLI.
- `prettier.configPath` replaces every repo's own Prettier config, so it can't carry a
  plugin for all projects.
- Even Better TOML indents arrays by the editor tab size, and Container Tools indents
  Dockerfile continuation lines by exactly one level.
