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

# rate_limits solo viene en planes con límites de uso y después de la primera respuesta.
read -r h5 h5_reset d7 d7_reset < <(jq -r '(.rate_limits // {}) as $r | [($r.five_hour.used_percentage | if . == null then "-" else round end), ($r.five_hour.resets_at // "-"), ($r.seven_day.used_percentage | if . == null then "-" else round end), ($r.seven_day.resets_at // "-")] | join(" ")' <<<"$input")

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
# Mismo amarillo que el de Sonnet para la rama.
BRANCH_COLOR='\e[38;5;214m'
out="${model_icon:+$model_icon }${model_color}$(gothic "$model")${RESET} | ${DIM}${dir##*/}${RESET}"
[[ -n $branch ]] && out+="${BRANCH_COLOR}(⎇ ${branch})${RESET}"
out+=" | ${color}${bar} ${pct}%${RESET}"
out+=" ${icon}"

# Límites de uso: 5hs = ventana de 5 horas; Sem = semana. Cada uno muestra el % consumido
# y el tiempo que falta para el reset. El color de Sem compara lo consumido con el % de la
# semana que ya pasó: rojo si vas más rápido que el calendario.
limit_color() {
  if   (( $1 >= 80 )); then printf '\e[31m'
  elif (( $1 >= 60 )); then printf '\e[33m'
  else                      printf '\e[32m'
  fi
}
# Segundos hasta el reset (acepta epoch en segundos o ms); vacío si no hay dato.
secs_left() {
  [[ $1 =~ ^[0-9]+$ ]] || return
  local t=$1
  (( t > 100000000000 )) && t=$(( t / 1000 ))
  local n=$(( t - $(printf '%(%s)T' -1) ))
  (( n < 0 )) && n=0
  printf '%s' "$n"
}
fmt_left() {
  local n=$1
  if   (( n >= 86400 )); then printf '%dd%dh' $(( n / 86400 )) $(( n % 86400 / 3600 ))
  elif (( n >= 3600 ));  then printf '%dh%02dm' $(( n / 3600 )) $(( n % 3600 / 60 ))
  else                        printf '%dm' $(( n / 60 ))
  fi
}
limits=()
if [[ $h5 != - ]]; then
  left=$(secs_left "$h5_reset")
  limits+=("5hs($(limit_color "$h5")${h5}%${RESET}${left:+${DIM}·$(fmt_left "$left")${RESET}})")
fi
if [[ $d7 != - ]]; then
  left=$(secs_left "$d7_reset")
  if [[ -n $left ]]; then
    elapsed=$(( (604800 - left) * 100 / 604800 ))
    (( elapsed < 0 )) && elapsed=0
    if   (( d7 <= elapsed ));      then wc='\e[32m'
    elif (( d7 <= elapsed + 15 )); then wc='\e[33m'
    else                                wc='\e[31m'
    fi
  else
    wc=$(limit_color "$d7")
  fi
  limits+=("Sem(${wc}${d7}%${RESET}${left:+${DIM}·$(fmt_left "$left")${RESET}})")
fi
(( ${#limits[@]} )) && out+=" | ${limits[*]} |"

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
# 1891: año de fundación, en letras góticas, amarillo de Sonnet, pegado al escudo.
out+="\n🚂${GOLD}${escudo} ${RESET}${BRANCH_COLOR}$(gothic 1891)${RESET}"
out+=" ${SILVER}${libertadores}${libertadores}${libertadores}${libertadores}${libertadores}"
out+=" ${intercontinental}${intercontinental}${intercontinental}"
out+="  ${ligas}${RESET}"

printf '%b' "$out"
