# shellcheck disable=SC1072,SC1073
() {
  local firefox="/c/Program Files/Mozilla Firefox/firefox.exe"
  local chrome="/c/Program Files/Google/Chrome/Application/chrome.exe"

  if [ -f "${firefox}" ]; then
    export BROWSER="${firefox}"
  elif [ -f "${chrome}" ]; then
    export BROWSER="${chrome}"
  fi
}

PATH=$(echo "${HOME}/.local/bin:${PATH}" | sed "s|/:|:|g" |
  sed -E "s|:[^:]+/games||g" | sed -E "s|:[^:]+/WindowsApps||" |
  sed -E "s|:[^:]+/System32/OpenSSH||" | sed -E "s|:[^:]+/System32/Wbem||")

export PATH
export USERPROFILE="1"

alias wp="wslpath"
alias wsl="wsl.exe"
alias ipco="ipconfig.exe"
alias pwsh="powershell.exe -NoLogo -NoProfile"
alias wff="fastfetch.exe -c paleofetch.jsonc"

__scoop_update_expr() {
  printf '%s' '$env:PATH="C:\Program Files\7-Zip;${env:PATH}"; scoop update -a; scoop cleanup -a -k'
}

__set_wsl_display() {
  local host
  host=$(ip r | grep "/20 dev eth0" |
    cut -d"/" -f1 | sed "s/\.0$/\.1/")

  if nc -zw1 "${host}" 6000; then
    export DISPLAY="${host}:0.0"

    XCURSOR_SIZE=$(( $(xrandr | grep "0\.00\*" |
      awk '{print $1}' | cut -d"x" -f2) / 27 ))
    export XCURSOR_SIZE

  else
    >&2 echo "X server is not running."
    return 1
  fi
}

expl() {
  (cd "${1:-${HOME}}" && { explorer.exe . || true; })
}
