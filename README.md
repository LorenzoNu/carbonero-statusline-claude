# status-line-manya

Status line para Claude Code, en dos renglones:

1. Emoji y color por modelo, nombre en gótica negrita, directorio, rama de git y
   barra de contexto de 10 bloques con emoji según el nivel.
2. Peñarol: el escudo, 5 Libertadores, 3 Intercontinentales y los 55
   campeonatos uruguayos (en grupos de 10). El escudo y las copas son íconos de
   una fuente a color propia, `fonts/PenarolIcons.otf`. A la derecha, el próximo
   partido y la posición en la Tabla Anual.

```
🗡️💀🥀 𝕺𝖕𝖚𝖘 5.5 | mirigi-backend | ⎇ prod3 | ▰▰▰▰▰▰▱▱▱▱ 63% 🙏
[escudo] [Libertadores ×5] [Intercontinental ×3]  [55 copas del Uruguayo]  │ ⚽ Def. Sporting (V) · dom 08/11 16:30  │ Anual 1º · 65 pts
```

Colores de la barra: verde (0–59%), amarillo (60–69%), naranja (70–79%), rojo parpadeante (80%+).

## Instalar

Requiere `bash` 4.2 o más nuevo, `jq` y `git`. Para el próximo partido y la Tabla
Anual también `curl`; sin él, la status line anda igual pero sin esos datos.
Cloná el repositorio y, desde su carpeta:

```bash
./install.sh
```

Hace todo esto:

- Copia `statusline.sh` y `statusline-match-data.sh` a `~/.claude/` y configura `statusLine` en
  `~/.claude/settings.json` sin tocar el resto del archivo.
- Antes de tocar nada guarda una copia de respaldo:
  - Tu status line anterior, si tenías otra, queda en
    `~/.claude/statusline.sh.bak-<fecha>`.
  - `settings.json` queda en `~/.claude/settings.json.bak-<fecha>`.
- Instala la fuente de íconos:
  - En Linux: la copia a `~/.local/share/fonts/penarol-icons/`, instala
    `fonts/50-penarol-icons.conf` en `~/.config/fontconfig/conf.d/` y refresca
    la caché.
  - En macOS: la copia a `~/Library/Fonts/`. No está probado en macOS.

Después **cerrá todas las ventanas de la terminal** y abrila de nuevo, porque la
terminal carga las fuentes solo al arrancar. Si los íconos se ven como cuadrados
con números adentro, la terminal todavía no la tomó.

En Tilix hay que cerrar todas las ventanas, porque es un único proceso. Para
probar sin cerrar nada, abrí una ventana aparte con `tilix --new-process`.

No hace falta configurar nada en la terminal: la fuente no reemplaza a la tuya,
solo aporta esos caracteres.

## Desinstalar

```bash
./uninstall.sh
```

Saca la status line, el script de partidos y su caché, la entrada `statusLine` de
`settings.json`, la fuente y la regla de fontconfig. Los respaldos `.bak-<fecha>` no se tocan; el script te dice
cuál es el último por si querés volver a tu status line anterior.

## Personalizar

Todo está en `statusline.sh`:

- **Emoji y color por modelo:** el bloque `case ${model,,} in`. Matchea por nombre
  (`*fable*`, `*opus*`...), así que vale para cualquier versión.
- **Emoji por nivel de contexto:** el bloque `if (( pct >= 80 ))`.
- **Campeonatos uruguayos:** `uruguayos=55`.
- **Margen izquierdo:** `padding` en `settings.json` (el instalador lo deja en 0, pegado a la izquierda; subilo si tu pantalla te recorta el borde).

La segunda línea mide unas 74 columnas sin los datos del partido, y unas 135 con
ellos. Si la ventana es más angosta, se corta por la
derecha.

El nombre del modelo y su versión van en letras y números góticos que también
vienen de `PenarolIcons.otf` (`U+100100` en adelante). Están encajados en la celda:

- Las mayúsculas ocupan 2 celdas, y por eso `gothic()` pone un espacio después de
  cada una.
- Las minúsculas, los números y el punto ocupan 1 celda.

Así no se montan unos sobre otros. `gothic()` convierte carácter por carácter
cualquier nombre que mande Claude Code ("Opus 6", "Sonnet 10.25"...), así que no
hay que tocar nada cuando salgan versiones nuevas. Para volver al texto normal,
cambiá `$(gothic "$model")` por `${model}`.

## Próximo partido y Tabla Anual

Al final de la segunda línea:

- **Próximo partido:** rival, `(L)` si Peñarol es local o `(V)` si es visitante, y día
  y hora en la zona horaria de tu computadora. Si todavía no hay horario, dice
  "a confirmar". Desaparece tres horas después de empezado el partido.
- **Tabla Anual:** posición y puntos de Peñarol.

Cómo se consiguen:

- `statusline.sh` nunca espera a la red: solo lee la caché en
  `~/.cache/carbonero-statusline/match.json`.
- Cuando arranca una sesión nueva de Claude Code, o si la caché tiene más de 6
  horas, lanza `statusline-match-data.sh` en segundo plano. Los datos aparecen en el
  siguiente refresco, a los pocos segundos.
- Si no hay conexión o una fuente falla, se siguen mostrando los datos anteriores.
  El partido se oculta si el dato tiene más de una semana, y la tabla si tiene más
  de tres días.

Fuentes:

- [ESPN](https://www.espn.com.uy/futbol/): el próximo partido en cualquier
  competencia, y las tablas del Apertura, el Intermedio y el Clausura, que sumadas
  dan la Anual. Los puntos ya descuentan las quitas de la AUF. Es la API que usa la
  web de ESPN, no una pública documentada, y puede cambiar sin aviso.
- [AUF](https://www.auf.org.uy/liga-auf-uruguaya/): si ESPN todavía no tiene el
  próximo partido, se toma del fixture de la Liga AUF. Ahí el rival aparece antes de
  que se fije el horario.

No se usa la tabla Anual de la AUF porque a veces queda atrasada varios días.
Tampoco [1891.uy](https://1891.uy), porque solo tiene partidos ya jugados.

Para sacar estos datos, borrá `~/.claude/statusline-match-data.sh`.

## Íconos

| Carácter | Ícono | Celdas |
|---|---|---|
| `U+100000` | Escudo de Peñarol | 2 (va seguido de un espacio) |
| `U+100001` | Copa Libertadores | 1 |
| `U+100002` | Copa Intercontinental | 1 |
| `U+100004` | Copa del Mundo (no se usa en la status line) | 1 |
| `U+100005` | Copa del Campeonato Uruguayo | 1 |
| `U+100100`–`U+100119` | Letras góticas A–Z | 2 |
| `U+10011A`–`U+100133` | Letras góticas a–z | 1 |
| `U+100134`–`U+10013D` | Números góticos 0–9 | 1 |
| `U+10013E` | Punto gótico | 1 |

Es una fuente **a color** (COLR/CPAL, como las de emojis):

- El escudo es negro con franjas y estrellas doradas.
- Las copas están dibujadas a mano, píxel por píxel, con luces y sombras: la
  Libertadores y la uruguaya plateadas con base de madera, la Intercontinental con la
  pelota dorada y la base negra, y la del Mundo dorada con las franjas verdes.

Como la terminal dibuja los glifos a color como imágenes, no les afecta el
antialiasing por subpíxeles y no salen bordes rojos y verdes. Si una terminal no
soporta fuentes a color, muestra la silueta en un solo color, el que le da la
status line. Para ese caso está la regla de fontconfig, que le saca el
antialiasing por subpíxeles a esta fuente.

Están dibujados píxel por píxel para **JetBrains Mono 12** a 96 dpi, que da una
celda de 10×22 px. Con otra fuente o tamaño se siguen viendo, pero pueden quedar
menos nítidos o recortados arriba y abajo.

## Archivos

```
status-line-manya/
├── install.sh / uninstall.sh
├── statusline.sh                 la status line
├── statusline-match-data.sh      baja el próximo partido y la Tabla Anual
└── fonts/
    ├── PenarolIcons.otf          la fuente que se instala
    ├── 50-penarol-icons.conf     regla de fontconfig (Linux)
    └── OFL.txt                   licencia de las letras y números góticos
```

## Créditos

- Escudo y trofeos (Libertadores, Copa del Mundo, Primera uruguaya): imágenes de
  [TheSportsDB](https://www.thesportsdb.com).
- Trofeo Intercontinental: ["Trofeo Copa Intercontinental 1960-2004"](https://commons.wikimedia.org/wiki/File:Trofeo_Copa_Intercontinental_1960-2004.png),
  Wikimedia Commons, CC0.
- Letras góticas: derivadas de [Noto Sans Math](https://fonts.google.com/noto/specimen/Noto+Sans+Math),
  SIL Open Font License 1.1.
- Números góticos: derivados de [UnifrakturCook](https://fonts.google.com/specimen/UnifrakturCook)
  (j. 'mach' wust, Peter Wiegel), SIL Open Font License 1.1. La licencia está
  en `fonts/OFL.txt`.

Los escudos y trofeos son marcas de sus dueños (Peñarol, CONMEBOL, FIFA, AUF). Esto
es para uso personal entre compañeros, no comercial.
