#!/usr/bin/env bash
# Per-character string slicing below needs a UTF-8 locale; the status line process may inherit C.
export LC_ALL=C.UTF-8
input=$(cat)

# Gothic letters and digits from the "Penarol Icons" font: A-Z at U+100100, a-z at
# U+10011A, 0-9 at U+100134 and "." at U+10013E, drawn to fit the terminal cell. Capitals
# are 2 cells wide, so each one is followed by a space. Anything else passes through,
# so any model name or future version number works unchanged.
gothic() {
  local s=$1 out='' c n
  for (( i = 0; i < ${#s}; i++ )); do
    c=${s:i:1}
    case $c in
      [A-Z]) printf -v n '%X' $(( 0x100100 + $(printf '%d' "'$c") - 65 )); printf -v c '%b ' "\\U00$n" ;;
      [a-z]) printf -v n '%X' $(( 0x10011A + $(printf '%d' "'$c") - 97 )); printf -v c '%b' "\\U00$n" ;;
      [0-9]) printf -v n '%X' $(( 0x100134 + c )); printf -v c '%b' "\\U00$n" ;;
      .)     c=$'\U0010013E' ;;
    esac
    out+=$c
  done
  printf '%s' "$out"
}

model=$(jq -r '.model.display_name // "?"' <<<"$input")
dir=$(jq -r '.workspace.current_dir // .cwd // ""' <<<"$input")
pct=$(jq -r '.context_window.used_percentage // 0 | round' <<<"$input")

branch=$(git --no-optional-locks -C "$dir" branch --show-current 2>/dev/null)

DIM='\e[2m'
BOLD='\e[1m'
RESET='\e[0m'

case ${model,,} in
  *fable*)  model_icon='🖤⚔️🥀💀🥀💀🥀⚔️🖤'; model_color='\e[38;5;196m' ;;
  *opus*)   model_icon='🗡️💀🥀';            model_color='\e[38;5;135m' ;;
  *sonnet*) model_icon='🪓';                 model_color='\e[38;5;214m' ;;
  *haiku*)  model_icon='🚬';                 model_color='\e[38;5;245m' ;;
  *)        model_icon='';                   model_color=$DIM ;;
esac

if   (( pct >= 80 )); then color='\e[5;31m';     icon='☣️'
elif (( pct >= 70 )); then color='\e[38;5;208m'; icon='🚨'
elif (( pct >= 60 )); then color='\e[33m';       icon='🙏'
else                       color='\e[32m';       icon='🧉'
fi

filled=$(( pct / 10 ))
(( filled > 10 )) && filled=10
bar=''
for (( i = 0; i < 10; i++ )); do
  (( i < filled )) && bar+='▰' || bar+='▱'
done

# Sin negrita: las letras góticas ya lo son, y la negrita falsa de la terminal las empasta.
out="${model_icon:+$model_icon }${model_color}$(gothic "$model")${RESET} | ${DIM}${dir##*/}${RESET}"
[[ -n $branch ]] && out+=" | ⎇ ${branch}"
out+=" | ${color}${bar} ${pct}%${RESET}"
out+=" ${icon}"
# Glifos de la fuente "Penarol Icons" (fonts/PenarolIcons.otf, la instala install.sh),
# generada con fuente/build_font.py. El escudo ocupa 2 celdas,
# por eso va seguido de un espacio.
GOLD='\e[38;2;245;200;0m'
SILVER='\e[38;2;200;200;210m'
escudo=$'\U00100000'
libertadores=$'\U00100001'
intercontinental=$'\U00100002'
uruguayo=$'\U00100005'  # versión de 1 celda

# Segunda línea: todo lo de Peñarol. Los 54 campeonatos uruguayos van en grupos
# de 10 para poder contarlos.
uruguayos=54
ligas=''
for (( i = 1; i <= uruguayos; i++ )); do
  ligas+=$uruguayo
  (( i % 10 == 0 && i < uruguayos )) && ligas+=' '
done
out+="\n🚂${GOLD}${escudo} ${RESET}"
out+=" ${SILVER}${libertadores}${libertadores}${libertadores}${libertadores}${libertadores}"
out+=" ${intercontinental}${intercontinental}${intercontinental}"
out+="  ${ligas}${RESET}"

printf '%b' "$out"
