#!/usr/bin/env bash
# Removes the status line, its settings.json entry and the icon font.
set -e
settings=~/.claude/settings.json

command -v jq >/dev/null || { echo "Falta jq: sudo apt install jq (o brew install jq)"; exit 1; }

rm -f ~/.claude/statusline.sh ~/.claude/statusline-match-data.sh
rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/carbonero-statusline"
if [[ -f $settings ]]; then
  jq 'del(.statusLine)' "$settings" > "$settings.tmp" && mv "$settings.tmp" "$settings"
fi

case $(uname -s) in
  Darwin)
    rm -f ~/Library/Fonts/PenarolIcons.otf
    ;;
  *)
    rm -rf "${XDG_DATA_HOME:-$HOME/.local/share}/fonts/penarol-icons"
    rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/fontconfig/conf.d/50-penarol-icons.conf"
    command -v fc-cache >/dev/null && fc-cache -f >/dev/null
    ;;
esac

backup=$(ls -t ~/.claude/statusline.sh.bak-* 2>/dev/null | head -1)
echo "Listo, se sacó la status line y la fuente."
[[ -n $backup ]] && echo "Si querés volver a tu status line anterior: mv $backup ~/.claude/statusline.sh y configurala en settings.json."
exit 0
