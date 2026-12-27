# shellcheck disable=SC2154
PKGS=(
  android-tools asciinema asciinema-agg-bin asciiquarium autocake bat
  bibata-cursor-theme bind breeze-plymouth claude-code cmake cmatrix
  cowsay curlie discord dive docker docker-compose eos-breeze-sddm eza
  fastfetch ffmpeg figlet ghostty github-cli go-yq goaccess gron htop hugo
  intellij-idea-community-edition "jdk${JAVA_VER}-openjdk" jq just kora-icon-theme
  krabby-bin lolcat meson moreutils ninja ollama ollama-rocm openbsd-netcat
  pastel perl-image-exiftool plymouth plymouth-kcm python-pdm python-pip
  rclone rsync sbctl shellcheck shfmt steam strace tcpdump telegram-desktop
  tmux tokei tree ttf-fira-code ttf-jetbrains-mono ttf-tahoma whois wireshark-cli
  wl-clipboard zsh zsh-autosuggestions zsh-completions zsh-syntax-highlighting
)

SETUP_DIR="${HOME}/Projects/setup"
DISTRO_NAME="EndeavourOS"
PLYMOUTH_THEME="breeze"
KEYBOARD_LAYOUT="us,il"

OLLAMA_BASE_MODEL="qwen3.6:27b-coding"
OLLAMA_AGENT_NAME="qwen-agent"
OLLAMA_NUM_CTX="32768"

set -eux

__kw() { kwriteconfig6 --file "${1}" --group "${2}" --key "${3}" "${@:4}"; }
__kw2() {
  kwriteconfig6 --file "${1}" --group "${2}" --group "${3}" --key "${4}" "${@:5}"
}

# shellcheck disable=SC2312
system_setup() {
  local locale="en_IL.UTF-8"
  local locale_status

  __get_gh_repo "${SETUP_DIR}" gchait/setup
  sudo cp -R "${SETUP_DIR}/${DISTRO_NAME}/Etc/"* /etc

  locale -a | grep -q "${locale%.*}" || {
    sudo sed -i "s/^#\(${locale%.*} UTF-8\)/\1/;s/^#\(en_US\.UTF-8 UTF-8\)/\1/" \
      /etc/locale.gen
    sudo locale-gen
  }

  locale_status=$(localectl status)

  grep -q "LANG=${locale}" <<< "${locale_status}" || sudo localectl set-locale \
    LANG="${locale}" LC_ADDRESS="${locale}" LC_IDENTIFICATION="${locale}" \
    LC_MEASUREMENT="${locale}" LC_MONETARY="${locale}" LC_NAME="${locale}" \
    LC_NUMERIC="${locale}" LC_PAPER="${locale}" LC_TELEPHONE="${locale}" \
    LC_TIME="${locale}"

  grep -q "VC Keymap: il" <<< "${locale_status}" || sudo localectl set-keymap il
  grep -q "X11 Layout: ${KEYBOARD_LAYOUT}" <<< "${locale_status}" ||
    sudo localectl set-x11-keymap "${KEYBOARD_LAYOUT}" "" "" grp:alt_shift_toggle
}

# shellcheck disable=SC2312
packages_setup() {
  local unwanted_pkgs=(
    amdvlk b43-fwcutter dialog dmraid endeavouros-konsole-colors eos-apps-info
    eos-log-tool eos-quickstart glances haveged iwd kdeconnect kgamma konsole kwin-x11
    lib32-amdvlk libdvdcss lsscsi nano nano-syntax-highlighting networkmanager-openvpn
    nilfs-utils ntp partitionmanager pkgfile plasma-x11-session print-manager sysfsutils
    usb_modeswitch welcome xf86-video-ati xl2tpd xorg-xinit xorg-xinput xorg-xkill xterm
  )
  local installed_unwanted orphans

  readarray -t installed_unwanted < <(yay -Qq "${unwanted_pkgs[@]}" 2> /dev/null)
  [[ "${#installed_unwanted[@]}" -eq 0 ]] ||
    yay -Rns --noconfirm "${installed_unwanted[@]}" 2> /dev/null || true

  readarray -t orphans < <(yay -Qdtq 2> /dev/null)
  [[ "${#orphans[@]}" -eq 0 ]] ||
    yay -Rns --noconfirm "${orphans[@]}" 2> /dev/null || true

  yay -Syu --needed --noconfirm "${PKGS[@]}" 2> /dev/null

  sudo install -m 0755 /dev/stdin /usr/local/bin/poke << 'EOF'
#!/bin/bash
while :; do
  POK=$(krabby random 1,3 --no-title --no-regional --no-gmax)
  read -r W H < <(awk "length>m{m=length} END{print m, NR}" <<< "${POK}") &&
    (( W < 1000 && H < 15 )) && break
done
echo "${POK}"
EOF
}

home_setup() {
  local shared_home="${SETUP_DIR}/Shared/Home"
  local service_menus="${HOME}/.local/share/kio/servicemenus"
  local kate_tool="${HOME}/.config/kate/externaltools/Run%20Shell%20Script.ini"

  __get_gh_repo "${HOME}/.zsh/p10k" romkatv/powerlevel10k
  cp "${shared_home}/.p10k.zsh" "${HOME}"
  cp "${shared_home}/.common.zsh" "${HOME}"
  cp -R "${SETUP_DIR}/${DISTRO_NAME}/Home/".[!.]* "${HOME}"

  mkdir -p "${HOME}/.claude" "${HOME}/.local/share/fonts" "${HOME}/Drive" \
    "${service_menus}"
  gsettings set org.gnome.desktop.interface gtk-enable-primary-paste true

  [[ -f "${kate_tool}" ]] &&
    sed -i 's/^executable=konsole$/executable=ghostty/' "${kate_tool}"
  printf '[Desktop Entry]\nHidden=true\n' \
    > "${service_menus}/com.mitchellh.ghostty.desktop"

  jq -n --arg m "${OLLAMA_AGENT_NAME}" --arg c "${OLLAMA_NUM_CTX}" '{
    "model": $m,
    "env": {
      "ANTHROPIC_API_KEY": "",
      "ANTHROPIC_AUTH_TOKEN": "ollama",
      "ANTHROPIC_BASE_URL": "http://127.0.0.1:11434",
      "ANTHROPIC_DEFAULT_HAIKU_MODEL": $m,
      "ANTHROPIC_DEFAULT_OPUS_MODEL": $m,
      "ANTHROPIC_DEFAULT_SONNET_MODEL": $m,
      "CLAUDE_CODE_ATTRIBUTION_HEADER": "0",
      "CLAUDE_CODE_DISABLE_TERMINAL_TITLE": "1",
      "CLAUDE_CODE_MAX_CONTEXT_TOKENS": $c,
      "CLAUDE_CODE_MAX_OUTPUT_TOKENS": "8192",
      "CLAUDE_CODE_SUBAGENT_MODEL": $m,
      "ENABLE_TOOL_SEARCH": "true"
    },
    "permissions": {
      "deny": [
        "Agent", "CronCreate", "CronDelete", "CronList", "ListAgents",
        "NotebookEdit", "PowerShell", "PushNotification", "RemoteTrigger",
        "ReportFindings", "ScheduleWakeup", "SendMessage", "ShareOnboardingGuide",
        "Skill", "TeamCreate", "TeamDelete", "WebFetch", "WebSearch", "Workflow"
      ]
    }
  }' > "${HOME}/.claude/settings.json.local"
  ln -sf "${HOME}/.claude/settings.json.local" "${HOME}/.claude/settings.json"

  jq -e '.mcpServers.duckduckgo' "${HOME}/.claude.json" 2> /dev/null ||
    claude mcp add --scope user duckduckgo -t stdio -- docker run -i --rm mcp/duckduckgo

  __install_fonts "${SETUP_DIR}"
  __setup_git_config \
    "${SETUP_DIR}/.user.csv" \
    "${SETUP_DIR}/Shared/.gitconfig.tpl" \
    "${HOME}/.gitconfig"
}

services_setup() {
  local sddm_themes="/usr/share/sddm/themes"
  sudo usermod -aG render,video "${USER}"
  sudo systemctl enable autocake lm_sensors
  sudo systemctl enable --force sddm

  docker ps 2> /dev/null || {
    sudo systemctl enable docker
    sudo usermod -aG docker "${USER}"
  }

  ollama ps 2> /dev/null || {
    local -i i=0
    sudo systemctl daemon-reload
    sudo systemctl enable --now ollama
    until ollama ps 2> /dev/null; do
      ((i++ < 30)) || return 1
      sleep 1
    done
  }

  ollama show "${OLLAMA_AGENT_NAME}" 2> /dev/null || {
    ollama pull "${OLLAMA_BASE_MODEL}"
    printf 'FROM %s\nPARAMETER num_ctx %d\n' \
      "${OLLAMA_BASE_MODEL}" "${OLLAMA_NUM_CTX}" |
      ollama create "${OLLAMA_AGENT_NAME}" -f /dev/stdin
  }

  sudo firewall-cmd --zone=public --query-service=ssh && {
    sudo firewall-cmd --permanent --remove-service=ssh --zone=public
    sudo firewall-cmd --reload
  }

  sudo systemctl disable --now NetworkManager-wait-online.service
  sudo systemctl disable --now avahi-daemon.service avahi-daemon.socket

  printf '[Icon Theme]\nInherits=Bibata-Modern-Classic\n' |
    sudo tee /usr/share/icons/default/index.theme

  sudo rm -rf \
    /usr/share/kstyle/themes/qtplastique.themerc \
    /usr/share/kstyle/themes/qtwindows.themerc \
    /usr/share/kwin/decorations/kwin4_decoration_qml_plastik \
    "${sddm_themes}/elarun" \
    "${sddm_themes}/maldives" \
    "${sddm_themes}/maya" \
    /usr/share/themes/Emacs

  sudo sed -i '/sourceSize\.\(width\|height\): parent\.\(width\|height\)/d' \
    "${sddm_themes}/eos-breeze/Background.qml"

  __set_default_shell
}

kde_setup() {
  local -
  set +x

  __kw kwinrc Effect-overview BorderActivate 9
  __kw kwinrc NightColor Active --type bool true
  __kw kwinrc NightColor NightTemperature 2800

  __kw kwinrc Plugins shakecursorEnabled --type bool false
  __kw kwinrc Plugins translucencyEnabled --type bool true
  __kw kwinrc Plugins wobblywindowsEnabled --type bool true
  __kw kwinrc Xwayland Scale 2

  __kw kwinrc "org.kde.kdecoration2" ButtonsOnLeft ""
  __kw kwinrc "org.kde.kdecoration2" ButtonsOnRight IAX
  __kw kwinrc "org.kde.kdecoration2" ShowToolTips --type bool false

  __kw kscreenlockerrc Daemon Timeout 45
  __kw ksmserverrc General confirmLogout --type bool false
  __kw ksplashrc KSplash Engine none
  __kw ksplashrc KSplash Theme None
  __kw bluedevilglobalrc General bluetoothBlocked --type bool true

  __kw kxkbrc Layout DisplayNames ","
  __kw kxkbrc Layout LayoutList "${KEYBOARD_LAYOUT}"
  __kw kxkbrc Layout Use --type bool true
  __kw kxkbrc Layout VariantList ","

  __kw kdeglobals General AccentColor 85,170,255
  __kw kdeglobals General TerminalApplication ghostty
  __kw kdeglobals General TerminalService com.mitchellh.ghostty.desktop
  __kw kdeglobals Icons Theme kora

  __kw2 powerdevilrc AC Display DimDisplayIdleTimeoutSec -- -1
  __kw2 powerdevilrc AC Display DimDisplayWhenIdle --type bool false
  __kw2 powerdevilrc AC Display TurnOffDisplayIdleTimeoutSec 1800
  __kw2 powerdevilrc AC SuspendAndShutdown AutoSuspendIdleTimeoutSec 3600
  __kw2 powerdevilrc AC SuspendAndShutdown PowerButtonAction 8
}

# shellcheck disable=SC2312
boot_setup() {
  local efi="/efi"
  local loader_conf="${efi}/loader/loader.conf"
  local quiet_params="quiet loglevel=3 rd.udev.log_level=3"
  quiet_params+=" vt.global_cursor_default=0 splash"
  local breeze_script="/usr/share/plymouth/themes/breeze/breeze.script"

  sudo test -f "${loader_conf}" && {
    sudo sed -i "s/^timeout.*/timeout 0/" "${loader_conf}"
    sudo grep -q "^editor" "${loader_conf}" ||
      printf 'editor no\n' | sudo tee -a "${loader_conf}"
  }

  sudo sed -i "1{/quiet/!s/$/ ${quiet_params}/}" /etc/kernel/cmdline

  sudo find "${efi}/loader/entries" -maxdepth 1 -name "*.conf" \
    ! -name "*-fallback.conf" 2> /dev/null |
    while read -r entry; do
      sudo sed -i "/quiet/!{/^options /s/$/ ${quiet_params}/}" "${entry}"
    done

  { grep -q "^Theme=${PLYMOUTH_THEME}$" /etc/plymouth/plymouthd.conf 2> /dev/null &&
    sudo grep -q 'title\.text = ""' "${breeze_script}" 2> /dev/null; } || {
    sudo plymouth-set-default-theme "${PLYMOUTH_THEME}"
    sudo sed -i 's/global\.title\.text = ".*"/global.title.text = ""/' \
      "${breeze_script}"
    sudo reinstall-kernels
  }
}

{
  system_setup
  packages_setup
  home_setup
  services_setup
  kde_setup
  boot_setup
} > /dev/null
