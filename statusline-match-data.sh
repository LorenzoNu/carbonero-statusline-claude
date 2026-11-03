#!/usr/bin/env bash
# Baja el próximo partido de Peñarol y su posición en la Tabla Anual y los deja en
# ~/.cache/carbonero-statusline/match.json para que statusline.sh los muestre.
# statusline.sh lo lanza en segundo plano una vez por sesión de Claude Code; nunca
# imprime nada y, si algo falla, deja los datos anteriores.
#
# Fuentes:
#   - ESPN (site.api.espn.com): próximo partido con hora, en cualquier competencia, y
#     las tablas de cada torneo del año, que sumadas dan la Anual. No es una API
#     documentada: si cambia, la status line simplemente deja de mostrar esos datos.
#   - AUF (auf.org.uy): si ESPN todavía no tiene el próximo partido, se toma del fixture
#     de la Liga AUF, que muestra rival y estadio antes de que se fije el horario.
export LC_ALL=C.UTF-8
session=${1:-}
dir=${XDG_CACHE_HOME:-$HOME/.cache}/carbonero-statusline
cache=$dir/match.json
team=2683   # Peñarol en ESPN
espn=https://site.api.espn.com/apis
auf=https://www.auf.org.uy/liga-auf-uruguaya/

mkdir -p "$dir" || exit 0
tmp=$(mktemp "$dir/.tmp.XXXXXX") || exit 0
trap 'rm -rf "$tmp" "$tmp".* "$dir/.lock"' EXIT

# El servidor de la AUF a veces tarda más de 20 segundos; como corre en segundo plano, no importa.
get() { curl -fsL --compressed -m "${2:-10}" -A 'Mozilla/5.0' "$1"; }
now=$(date +%s)

# Próximo partido según ESPN: el primero que todavía no empezó.
next=$(get "$espn/site/v2/sports/soccer/all/teams/$team/schedule?fixture=true" | jq -c --arg t "$team" --argjson now "$now" '
  [.events[]? | select(.competitions[0].status.type.state == "pre")] | sort_by(.date) | first // empty
  | .competitions[0] as $c
  | ($c.competitors[] | select(.team.id != $t)) as $r
  | ($c.competitors[] | select(.team.id == $t)) as $p
  | { rival: ($r.team.shortDisplayName // $r.team.displayName),
      home: ($p.homeAway == "home"),
      competition: (.league.shortName // .league.name // null),
      epoch: (.date | .[0:16] | strptime("%Y-%m-%dT%H:%M") | mktime),
      time_known: (.timeValid != false),
      source: "espn", at: $now }' 2>/dev/null)

# Si ESPN no lo tiene, el fixture de la AUF: el primer partido de Peñarol sin resultado
# cuya fecha no pasó (la AUF a veces tarda días en cargar los resultados) o que todavía
# no tiene fecha. Las horas de la AUF son de Uruguay (UTC-3, sin horario de verano).
if [[ -z $next ]]; then
  next=$(get "$auf" 30 | awk '
    function trim(s) { gsub(/^[ \t\r]+|[ \t\r]+$/, "", s); return s }
    function flush() {
      # [^ ]* y no "." para la ñ: en UTF-8 son dos bytes y en Latin-1 uno.
      if (k >= 2 && (a[1] ~ /Pe[^ ]*arol/ || a[2] ~ /Pe[^ ]*arol/) && res !~ /[0-9]/)
        printf "%s\t%s\t%s\t%s\n", a[1], a[2], date, venue
    }
    /item-fixture/ { flush(); on = 1; k = 0; res = ""; st = 0; date = ""; venue = ""; next }
    !on { next }
    st == 1 { if ($0 ~ /<\/div>/) { sub(/<\/div>.*/, ""); res = res $0; st = 0 } else res = res $0; next }
    st == 2 {
      if ($0 ~ /<strong>/) { d = $0; sub(/.*<strong>/, "", d); sub(/<\/strong>.*/, "", d); date = trim(d); next }
      if ($0 ~ /<\/div>/) { st = 0; next }
      if (venue == "" && trim($0) != "") venue = trim($0)
      next
    }
    k < 2 && /class="hidden-xs">/ { s = $0; sub(/.*class="hidden-xs">/, "", s); sub(/<\/span>.*/, "", s); a[++k] = trim(s); next }
    /class="[^"]*resultado/ { st = 1; s = $0; sub(/.*resultado[^>]*>/, "", s)
      if (s ~ /<\/div>/) { sub(/<\/div>.*/, "", s); res = s; st = 0 } else res = s; next }
    /class="[^"]*fecha_estadio/ { st = 2; next }
    END { flush() }' | iconv -f latin1 -t utf-8 2>/dev/null | jq -R -s -c --argjson now "$now" '
    [ split("\n")[] | select(length > 0) | split("\t")
      | { home: (.[0] | test("Pe.arol")), local: .[0], visit: .[1], d: .[2] }
      | .rival = (if .home then .visit else .local end)
      | .epoch = (if (.d | test("^[0-9]{2}/[0-9]{2}/[0-9]{4} - [0-9]{2}:[0-9]{2}"))
                  then (.d | .[0:18] | strptime("%d/%m/%Y - %H:%M") | mktime + 10800) else null end)
      | select(.epoch == null or .epoch > $now - 10800) ]
    | first // empty
    | { rival, home, competition: "Liga AUF", epoch, time_known: (.epoch != null), source: "auf", at: $now }' 2>/dev/null)
fi

# Tabla Anual: suma de las tablas de todos los torneos del año en ESPN (en 2026,
# Apertura + Intermedio + Clausura). Los puntos de ESPN ya descuentan las quitas.
season=$(get "$espn/v2/sports/soccer/uru.1/standings" | jq -r '.seasons[0].year // empty' 2>/dev/null)
anual=
if [[ $season =~ ^[0-9]{4}$ ]]; then
  for t in 1 2 3 4 5 6 7 8; do
    get "$espn/v2/sports/soccer/uru.1/standings?season=$season&seasontype=$t" > "$tmp.s$t" 2>/dev/null || rm -f "$tmp.s$t"
  done
  anual=$(cat "$tmp".s* 2>/dev/null | jq -s -c --arg t "$team" --argjson now "$now" '
    # unique_by por torneo: si ESPN devolviera la misma tabla para dos tipos, no se cuenta dos veces.
    [ .[] | .children[]? | {stage: .name, entries: .standings.entries} ] | unique_by(.stage)
    | [ .[].entries[]? | { id: .team.id, s: (reduce .stats[] as $x ({}; . + {($x.name): $x.value})) } ]
    | group_by(.id)
    | map({ id: .[0].id, pts: (map(.s.points // 0) | add), dif: (map(.s.pointDifferential // 0) | add),
            gf: (map(.s.pointsFor // 0) | add), pj: (map(.s.gamesPlayed // 0) | add) })
    | sort_by(-.pts, -.dif, -.gf)
    | (map(.id) | index($t)) as $i
    | if $i == null then empty
      else { pos: ($i + 1), pts: .[$i].pts, pj: .[$i].pj, teams: length, at: $now } end' 2>/dev/null)
fi

# Si una descarga falló se conserva el dato anterior. session y fetched_at se escriben
# siempre, para no reintentar en cada refresco cuando no hay conexión.
old=$(cat "$cache" 2>/dev/null)
jq -e 'type == "object"' <<<"$old" >/dev/null 2>&1 || old='{}'
jq -c --arg s "$session" --argjson now "$now" --argjson next "${next:-null}" --argjson anual "${anual:-null}" '
  { session: $s, fetched_at: $now, next: ($next // .next), anual: ($anual // .anual) }' <<<"$old" > "$tmp" 2>/dev/null \
  && [[ -s $tmp ]] && mv "$tmp" "$cache"
exit 0
