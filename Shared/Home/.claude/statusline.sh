#!/bin/sh

tab=$(printf '\t')
IFS="${tab}" read -r model dir ctx << EOF
$(jq -r '[.model.display_name, .workspace.current_dir, (.context_window.used_percentage // "")] | @tsv')
EOF

branch=$(git --no-optional-locks -C "${dir}" branch --show-current 2> /dev/null)
case "${dir}" in
"${HOME}" | "${HOME}"/*) dir="~${dir#"${HOME}"}" ;;
esac

sep=' \033[90m·\033[0m '
printf '\033[35m%s\033[0m' "${model}"
printf "${sep}"'\033[34m%s\033[0m' "${dir}"
[ -n "${branch}" ] && printf "${sep}"'\033[32m%s\033[0m' "${branch}"
[ -n "${ctx}" ] && printf "${sep}"'\033[33mctx %.0f%%\033[0m' "${ctx}"
printf '\n'
