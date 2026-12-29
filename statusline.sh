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

# Glifos de la fuente "Penarol Icons" (fonts/PenarolIcons.otf, la instala install.sh).
# El escudo ocupa 2 celdas, por eso va seguido de un espacio.
GOLD='\e[38;2;245;200;0m'
SILVER='\e[38;2;200;200;210m'
escudo=$'\U00100000'
libertadores=$'\U00100001'
intercontinental=$'\U00100002'
uruguayo=$'\U00100005'  # versión de 1 celda

# Segunda línea: todo lo de Peñarol. Los 55 campeonatos uruguayos van en grupos
# de 10 para poder contarlos.
uruguayos=55
ligas=''
for (( i = 1; i <= uruguayos; i++ )); do
  ligas+=$uruguayo
  (( i % 10 == 0 && i < uruguayos )) && ligas+=' '
done
out+="\n${GOLD}${escudo} ${RESET}"
out+=" ${SILVER}${libertadores}${libertadores}${libertadores}${libertadores}${libertadores}"
out+=" ${intercontinental}${intercontinental}${intercontinental}"
out+="  ${ligas}${RESET}"

# Próximo partido y posición en la Tabla Anual. Los baja statusline-match-data.sh en
# segundo plano una vez por sesión (o si la caché tiene más de 6 horas); acá solo se lee
# la caché, así que la status line nunca espera a la red. Sin el script o sin datos, no
# se muestra nada.
match_dir=${XDG_CACHE_HOME:-$HOME/.cache}/carbonero-statusline
match_cache=$match_dir/match.json
fetcher=$(dirname "$0")/statusline-match-data.sh
printf -v now '%(%s)T' -1
if [[ -x $fetcher ]]; then
  session=$(jq -r '.session_id // ""' <<<"$input")
  read -r c_session c_time < <(jq -r '"\(.session // "-") \(.fetched_at // 0)"' "$match_cache" 2>/dev/null)
  if [[ $c_session != "$session" ]] || (( now - ${c_time:-0} > 21600 )); then
    mkdir -p "$match_dir"
    # El lock evita que varios refrescos seguidos lancen varias descargas. Lo borra el
    # script al terminar; si quedó colgado, se descarta a los 2 minutos.
    find "$match_dir" -maxdepth 1 -name .lock -mmin +2 -exec rmdir {} + 2>/dev/null
    if mkdir "$match_dir/.lock" 2>/dev/null; then
      if command -v setsid >/dev/null; then
        setsid -f "$fetcher" "$session" </dev/null >/dev/null 2>&1
      else
        nohup "$fetcher" "$session" </dev/null >/dev/null 2>&1 &
      fi
    fi
  fi
fi
# Campos separados por "|" (no por tab: read junta los tabs vacíos seguidos).
IFS='|' read -r m_rival m_cond m_when a_pos a_pts < <(jq -r --argjson now "$now" '
  def dia: ["dom","lun","mar","mié","jue","vie","sáb"][strflocaltime("%w") | tonumber];
  # [...] | first: si uno no pasa el filtro queda en null sin descartar al otro.
  ([.next | select(. != null and .at > $now - 604800 and (.epoch == null or .epoch > $now - 10800))] | first) as $n
  | ([.anual | select(. != null and .at > $now - 259200)] | first) as $a
  | [ ($n.rival // ""),
      (if $n == null then "" elif $n.home then "L" else "V" end),
      (if $n == null then ""
       elif $n.epoch == null then "a confirmar"
       else ($n.epoch | "\(dia) \(strflocaltime("%d/%m"))") + (if $n.time_known then ($n.epoch | strflocaltime(" %H:%M")) else "" end)
       end),
      ($a.pos // ""), ($a.pts // "") ] | join("|")' "$match_cache" 2>/dev/null)
[[ -n $m_rival ]] && out+="  ${DIM}│${RESET} ⚽ ${m_rival} ${DIM}(${m_cond}) · ${m_when}${RESET}"
[[ -n $a_pos ]] && out+="  ${DIM}│ Anual${RESET} ${GOLD}${a_pos}º${RESET} ${DIM}· ${a_pts} pts${RESET}"

printf '%b' "$out"
