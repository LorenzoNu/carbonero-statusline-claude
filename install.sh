#!/usr/bin/env bash
# Installs the status line into ~/.claude, installs the icon font and points settings.json at it.
set -e
here=$(cd "$(dirname "$0")" && pwd)
settings=~/.claude/settings.json
stamp=$(date +%Y%m%d-%H%M%S)

command -v jq >/dev/null || { echo "Falta jq: sudo apt install jq (o brew install jq)"; exit 1; }

mkdir -p ~/.claude
# Si ya había otra status line, la guarda antes de reemplazarla.
if [[ -f ~/.claude/statusline.sh ]] && ! cmp -s "$here/statusline.sh" ~/.claude/statusline.sh; then
  cp ~/.claude/statusline.sh ~/.claude/statusline.sh.bak-$stamp
  echo "Tu status line anterior quedó en ~/.claude/statusline.sh.bak-$stamp"
fi
cp "$here/statusline.sh" ~/.claude/statusline.sh
chmod +x ~/.claude/statusline.sh
# Próximo partido y Tabla Anual. Sin curl la status line anda igual, pero sin esos datos.
cp "$here/statusline-match-data.sh" ~/.claude/statusline-match-data.sh
chmod +x ~/.claude/statusline-match-data.sh
command -v curl >/dev/null || echo "Aviso: falta curl, así que no se van a ver el próximo partido ni la Tabla Anual."

[[ -f $settings ]] || echo '{}' > "$settings"
cp "$settings" "$settings.bak-$stamp"
jq '.statusLine = {"type":"command","command":"~/.claude/statusline.sh","padding":0}' "$settings" > "$settings.tmp" \
  && mv "$settings.tmp" "$settings"

# Fuente con el escudo y las copas (caracteres U+100000 en adelante).
case $(uname -s) in
  Darwin)
    cp "$here/fonts/PenarolIcons.otf" ~/Library/Fonts/PenarolIcons.otf
    ;;
  *)
    fonts=${XDG_DATA_HOME:-$HOME/.local/share}/fonts/penarol-icons
    conf=${XDG_CONFIG_HOME:-$HOME/.config}/fontconfig/conf.d
    mkdir -p "$fonts" "$conf"
    rm -f "$fonts"/*.otf
    cp "$here/fonts/PenarolIcons.otf" "$fonts/"
    # Solo cuenta en terminales sin fuentes a color: antialiasing en gris para esta fuente.
    cp "$here/fonts/50-penarol-icons.conf" "$conf/"
    command -v fc-cache >/dev/null && fc-cache -f "$fonts" >/dev/null
    ;;
esac

echo "Listo. Cerrá TODAS las ventanas de la terminal y abrila de nuevo (carga las fuentes al arrancar),"
echo "después reiniciá Claude Code para ver la status line."
