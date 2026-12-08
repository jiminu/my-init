# my-init

Multi-platform personal machine bootstrap and app configuration repository.
Currently provides macOS onboarding and Rex terminal configuration; Windows setup will be added later under `windows/`.

---

## Quickstart for macOS

Open Terminal and run:

```bash
script="$(curl -fsSL https://raw.githubusercontent.com/jiminu/my-init/main/macos/bootstrap.sh)" && /bin/bash -c "$script"
```

Or clone the repository and run manually:

```bash
git clone https://github.com/jiminu/my-init.git ~/.my-init
cd ~/.my-init
./macos/bootstrap.sh
```

### What it does
1. **Xcode Command Line Tools**: Checks and triggers installation if missing.
2. **Homebrew**: Installs Homebrew and sets up `PATH` automatically for Apple Silicon and Intel.
3. **App & Tool Installation**: Installs all GUI apps and tools declared in `macos/Brewfile` via `brew bundle`.
4. **macOS Developer Defaults**:
   - **Dark Mode**: Automatically activates Dark Mode.
   - **Battery**: Always show battery percentage (%) in menu bar.
   - **Keyboard**: Fast key repeat rate (`KeyRepeat = 2`, `InitialKeyRepeat = 15`).
   - **Trackpad**:
     - Tap to click enabled.
     - Three-finger drag enabled (`TrackpadThreeFingerDrag`).
   - **Dock**:
     - Automatically hide Dock.
     - Hide recent applications in Dock.
   - **Finder**:
     - Show all filename extensions.
     - Search current folder by default (`FXDefaultSearchScope = SCev`).
     - Preferred column view by default (`FXPreferredViewStyle = clmv`).
5. **Rex Configuration**: If Rex is installed (`/Applications/Rex.app`, `~/Applications/Rex.app`, or `rex` on `PATH`), `bootstrap.sh` prompts whether to apply saved Rex configuration via `./macos/rex.sh`. If Rex is not installed, it skips automatically without prompting.
6. **Selfishell Integration**: Prompts to run [selfishell](https://github.com/jiminu/selfishell) installation with `--setup` for a complete Zsh/Neovim developer environment.

---

## Rex Configuration

Apply only the Rex configuration on macOS:

```bash
./macos/rex.sh
```

- Automatically skips without error when Rex is not installed.
- When `rex` CLI is available on `PATH`, validates `init.lua` with `rex config check` before modifying any target files.
- Copies `config/rex/init.lua` to `${XDG_CONFIG_HOME:-$HOME/.config}/rex/init.lua` and `config/rex/macos/shortcuts.json` to `~/Library/Application Support/com.superlogical.rex/Shortcuts/shortcuts.json` atomically (backing up differing existing regular files with `.bak.<timestamp>`, and refusing to overwrite symlinks).
- Applies portable `defaults write com.superlogical.rex` preferences (theme IDs, interface style, font, option-as-alt, tab/sidebar layout, quick terminal placement, and agent/server flags including `rex.client.remoteControl=true`).
- Note on font prerequisite: `JetBrainsMonoNL Nerd Font Mono` is referenced in Rex defaults and is not installed by `macos/Brewfile` (installed via `selfishell` or manually).
- Excludes machine-specific state and custom themes (`Workspace.customThemes`, window frames, session state, client label, sync servers, and updater metadata).

---

## Updating Your Brewfile

Whenever you install new tools or apps and want to sync your configuration:

```bash
brew bundle dump --force --file=./macos/Brewfile
git add macos/Brewfile
git commit -m "chore: update Brewfile"
git push
```

---

## Project Structure

- [macos/bootstrap.sh](macos/bootstrap.sh): Main macOS onboarding entry point
- [macos/Brewfile](macos/Brewfile): Declarative list of Homebrew casks for GUI apps
- [macos/rex.sh](macos/rex.sh): Idempotent Rex terminal configuration script for macOS
- [config/rex/init.lua](config/rex/init.lua): Rex Lua keybindings
- [config/rex/macos/shortcuts.json](config/rex/macos/shortcuts.json): Rex macOS app shortcuts
