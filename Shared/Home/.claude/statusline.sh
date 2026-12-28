#!/bin/sh

{
  read -r model
  read -r effort
  read -r dir
  read -r ctx
  read -r five
  read -r week
} << EOF
$(jq -r '.model.display_name, .effort.level, .workspace.current_dir,
  .context_window.used_percentage, .rate_limits.five_hour.used_percentage,
  .rate_limits.seven_day.used_percentage
  | . // "" | if type == "number" then round else . end' || true)
EOF

level() {
  pct="${1}"
  if [ "${pct}" -ge 80 ]; then
    color=31
  elif [ "${pct}" -ge 50 ]; then
    color=33
  else
    color=32
  fi
}

head='' oid='' dirty=''
while IFS= read -r line; do
  case "${line}" in
  '# branch.oid '*) oid="${line#'# branch.oid '}" ;;
  '# branch.head '*) head="${line#'# branch.head '}" ;;
  '#'*) ;;
  ?*)
    dirty='*'
    break
    ;;
  *) ;;
  esac
done << EOF
$(git --no-optional-locks -C "${dir}" status --porcelain=v2 --branch \
  2> /dev/null || true)
EOF
[ "${head}" = '(detached)' ] && head="${oid%"${oid#???????}"}"

case "${dir}" in
"${HOME}" | "${HOME}"/*) dir="~${dir#"${HOME}"}" ;;
*) ;;
esac

set -f
IFS=/
# shellcheck disable=SC2086
set -- ${dir}
unset IFS
set +f
short="${1}"
[ "${#}" -gt 0 ] && shift
i=0
for seg in "${@}"; do
  i=$((i + 1))
  if [ "${i}" -eq "${#}" ]; then
    short="${short}/${seg}"
  elif [ $((${#} - i)) -gt 3 ]; then
    [ "${i}" -eq 1 ] && short="${short}/…"
  else
    case "${seg}" in
    .*) short="${short}/${seg%"${seg#??}"}" ;;
    *) short="${short}/${seg%"${seg#?}"}" ;;
    esac
  fi
done
dir="${short:-/}"

sep=' \033[90m·\033[0m '
printf '\033[35m%s\033[0m' "${model}"
[ -n "${effort}" ] && printf ' \033[90m%s\033[0m' "${effort}"
printf "${sep}"'\033[34m%s\033[0m' "${dir}"
[ -n "${head}" ] && printf "${sep}"'\033[32m%s\033[33m%s\033[0m' "${head}" "${dirty}"
if [ -n "${ctx}" ]; then
  level "${ctx}"
  filled=$(((pct + 10) / 20))
  [ "${filled}" -gt 5 ] && filled=5
  bar=''
  i=0
  while [ "${i}" -lt 5 ]; do
    if [ "${i}" -lt "${filled}" ]; then bar="${bar}▰"; else bar="${bar}▱"; fi
    i=$((i + 1))
  done
  printf "${sep}"'\033[%sm%s %s%%\033[0m' "${color}" "${bar}" "${pct}"
fi
for limit in "5h ${five}" "7d ${week}"; do
  value="${limit#* }"
  [ -n "${value}" ] || continue
  level "${value}"
  printf "${sep}"'\033[%sm%s %s%%\033[0m' "${color}" "${limit%% *}" "${pct}"
done
printf '\n'
