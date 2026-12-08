#!/bin/bash
# Pruebas de Escaner con ficheros inofensivos: EICAR (el fichero de prueba
# shellcheck disable=SC2016  # texto literal a propósito: regla YARA y EICAR
# que reconocen todos los antivirus) y una regla YARA propia.
#   pruebas/probar.sh [ruta a escanear]
# Necesita clamd en marcha. No consulta nada online.

DIR=$(cd "$(dirname "$0")/.." && pwd)
ESC=${1:-$DIR/escanear}
TD=$(mktemp -d)
trap 'rm -rf "$TD"' EXIT
export HOME=$TD/casa XDG_STATE_HOME=$TD/estado
mkdir -p "$HOME" "$TD/f"

printf 'rule prueba_escanear { strings: $a = "ESCANEAR-PRUEBA-YARA" condition: $a }\n' > "$TD/regla.yar"
yarac "$TD/regla.yar" "$TD/regla.yarc" || exit 1
export ESCANEAR_YARA=$TD/regla.yarc

# EICAR por partes, para que este script no salte en ningún antivirus
e1='X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR'
e2='-STANDARD-ANTIVIRUS-TEST-FILE!$H+H*'
printf '%s%s' "$e1" "$e2" > "$TD/f/eicar.com"
echo "texto normal" > "$TD/f/limpio.txt"
echo "aqui va ESCANEAR-PRUEBA-YARA dentro" > "$TD/f/marca.txt"
(cd "$TD/f" && python3 -I -m zipfile -c eicar.zip eicar.com && mkdir -p z && cp marca.txt z/ && python3 -I -m zipfile -c marca.zip z && rm -r z)
chmod 644 "$TD"/f/*

fallos=0
mira() {
	local f=$1 esperado=$2 r
	r=$("$ESC" --offline --tsv "$TD/f/$f" | cut -f1)
	if [ "$r" = "$esperado" ]; then
		echo "ok    $f → $r"
	else
		echo "FALLO $f → ${r:-nada} (se esperaba $esperado)"
		fallos=$((fallos + 1))
	fi
}

mira limpio.txt LIMPIO
mira eicar.com INFECTADO
mira marca.txt SOSPECHOSO
mira eicar.zip INFECTADO
mira marca.zip SOSPECHOSO

# clamd caído: tiene que analizar con clamscan
mkdir -p "$TD/sinclamd"
printf '#!/bin/bash\necho "ERROR: Could not connect to clamd on LocalSocket /run/clamav/clamd.ctl: No such file or directory"\nexit 2\n' > "$TD/sinclamd/clamdscan"
chmod +x "$TD/sinclamd/clamdscan"
r=$(PATH=$TD/sinclamd:$PATH "$ESC" --offline --tsv "$TD/f/eicar.com" | cut -f1)
if [ "$r" = INFECTADO ]; then
	echo "ok    clamd caído: analiza con clamscan"
else
	echo "FALLO clamd caído → ${r:-nada} (se esperaba INFECTADO)"; fallos=$((fallos + 1))
fi

# Comprimidos con trampa
python3 -I - "$TD/f" <<'PY'
import io, sys, tarfile, zipfile
d = sys.argv[1]
with tarfile.open(d + "/marca.tar.gz", "w:gz") as t:
    data = b"y ESCANEAR-PRUEBA-YARA en un tar\n"
    i = tarfile.TarInfo("dentro/marca.txt"); i.size = len(data); t.addfile(i, io.BytesIO(data))
with zipfile.ZipFile(d + "/escapa.zip", "w") as z:
    z.writestr("../../fuera-escanear.txt", "ESCANEAR-PRUEBA-YARA")
with zipfile.ZipFile(d + "/bomba.zip", "w", zipfile.ZIP_DEFLATED) as z:
    with z.open("ceros.bin", "w", force_zip64=True) as e:
        for _ in range(300):
            e.write(bytes(1024 * 1024))
PY
mira marca.tar.gz SOSPECHOSO
mira escapa.zip SOSPECHOSO
if [ -e "$TD/fuera-escanear.txt" ] || [ -e "$(dirname "$TD")/fuera-escanear.txt" ] || [ -e /tmp/fuera-escanear.txt ]; then
	echo "FALLO un ../../ del zip salió de su carpeta"; fallos=$((fallos + 1))
else
	echo "ok    un ../../ del zip no sale de su carpeta"
fi
antes=$(df --output=avail /tmp | tail -1)
mira bomba.zip LIMPIO
echo "      bomba de 300 MB: $(( (antes - $(df --output=avail /tmp | tail -1)) / 1024 )) MB usados en /tmp al terminar"

# Demasiado grande para ClamAV: fichero disperso, no ocupa disco
truncate -s 450M "$TD/f/enorme.iso"
mira enorme.iso "NO ANALIZADO"

# Cuarentena y restaurar
cp "$TD/f/limpio.txt" "$TD/f/apartar.sh"; chmod 750 "$TD/f/apartar.sh"
q=$("$ESC" --accion cuarentena "$TD/f/apartar.sh" >/dev/null; ls "$HOME/Cuarentena/"*apartar.sh)
if [ ! -e "$TD/f/apartar.sh" ] && [ "$(stat -c %a "$q")" = 0 ] && grep -q "^origen=$TD/f/apartar.sh$" "$q.info" && [ "$(stat -c %a "$HOME/Cuarentena")" = 700 ]; then
	echo "ok    cuarentena: sin permisos, con ficha y carpeta privada"
else
	echo "FALLO cuarentena"; fallos=$((fallos + 1))
fi
echo "otro" > "$TD/f/apartar.sh"
"$ESC" --accion restaurar "$q" >/dev/null
if [ -e "$TD/f/apartar (restaurado).sh" ] && [ "$(stat -c %a "$TD/f/apartar (restaurado).sh")" = 750 ] && [ "$(cat "$TD/f/apartar.sh")" = otro ] && [ ! -e "$q.info" ]; then
	echo "ok    restaurar: no pisa el que hay, recupera permisos y quita la ficha"
else
	echo "FALLO restaurar"; ls -la "$TD/f"; fallos=$((fallos + 1))
fi

# Modo anónimo con Tor apagado: no consulta nada y lo dice
printf 'online=si\nanonimo=si\ntor=127.0.0.1:9\n' > "$HOME/.config/escanear/ajustes"
r=$("$ESC" --tsv "$TD/f/limpio.txt")
if grep -q "Tor no disponible" <<< "$r" && grep -q "VT omitido en modo anónimo" <<< "$r"; then
	echo "ok    modo anónimo sin Tor: no consulta y avisa"
else
	echo "FALLO modo anónimo: $r"; fallos=$((fallos + 1))
fi
rm -f "$HOME/.config/escanear/ajustes"

# Modo anónimo con todas las claves puestas: ninguna conexión lleva clave,
# ninguna va a una fuente con clave y todas van por Tor. La red simulada
# contesta, para que recorra todas las fuentes y no se pare en la primera
for k in vt abusech otx osm; do echo "clave-de-prueba-$k" > "$HOME/.config/escanear/$k-api-key"; done
printf 'online=si\nanonimo=si\n' > "$HOME/.config/escanear/ajustes"
mkdir -p "$TD/red"
printf '#!/bin/bash\nfor a in "$@"; do printf "%%s " "$a"; [ -f "${a#@}" ] && cat "${a#@}"; done >> %s/red/curl.log; echo >> %s/red/curl.log\nprintf "{}\\n200"\n' "$TD" "$TD" > "$TD/red/curl"
chmod +x "$TD/red/curl"
echo '{"dependencies":{"x":"1"}}' > "$TD/f/package.json"
PATH=$TD/red:$PATH "$ESC" --tsv "$TD/f/limpio.txt" "$TD/f/package.json" >/dev/null
PATH=$TD/red:$PATH "$ESC" --osm package lodash npm >/dev/null
conexiones=$(grep -c . "$TD/red/curl.log")
con_clave=$(grep -ciE 'clave-de-prueba|x-apikey|auth-key|x-otx-api-key|authorization' "$TD/red/curl.log")
con_fuente=$(grep -ciE 'virustotal|abuse\.ch|opensourcemalware' "$TD/red/curl.log")
sin_tor=$(grep -vc -- '--socks5-hostname' "$TD/red/curl.log")
if [ "$conexiones" -gt 0 ] && [ "$con_clave" = 0 ] && [ "$con_fuente" = 0 ] && [ "$sin_tor" = 0 ]; then
	echo "ok    modo anónimo con claves puestas: $conexiones conexiones, ninguna con clave y todas por Tor"
else
	echo "FALLO modo anónimo: $conexiones conexiones, $con_clave con clave, $con_fuente a fuentes con clave, $sin_tor sin Tor"; fallos=$((fallos + 1))
fi
rm -f "$HOME/.config/escanear/ajustes" "$HOME"/.config/escanear/*-api-key

# Vigilancia: torrent escrito a trozos, descarga renombrada, vídeo grande y
# archivo grande que no es vídeo. notify-send simulado: apunta y se cierra sin elegir.
mkdir -p "$TD/bin" "$TD/vig"
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "%s/avisos"\n' "$TD" > "$TD/bin/notify-send"
chmod +x "$TD/bin/notify-send"
PATH=$TD/bin:$PATH ESCANEAR_ESTABLE=6 "$ESC" --vigilar "$TD/vig" &
vig=$!
sleep 2
{ printf '%s' "$e1"; } > "$TD/vig/torrent.bin"; sleep 3
{ printf '%s' "$e2"; } >> "$TD/vig/torrent.bin"
printf '%s%s' "$e1" "$e2" > "$TD/vig/web.exe.part"; mv "$TD/vig/web.exe.part" "$TD/vig/web.exe"
sleep 4
web_rapido=$(grep -c "web.exe" "$TD/avisos" 2>/dev/null)
{ printf '\x00\x00\x00\x18ftypmp42'; head -c 4096 /dev/zero; } > "$TD/vig/peli.mp4"; truncate -s 450M "$TD/vig/peli.mp4"
truncate -s 450M "$TD/vig/disco.img"
sleep 25
kill $vig; pkill -P $vig 2>/dev/null; sleep 1
n() { grep -c "$1" "$TD/avisos" 2>/dev/null; }
r() {
	if [ "$1" = "$2" ]; then echo "ok    $3"; else echo "FALLO $3: $1, se esperaba $2"; fallos=$((fallos + 1)); fi
}
r "$web_rapido" 1 "descarga renombrada desde .part: aviso antes de 4 segundos"
r "$(n torrent.bin)" 1 "torrent escrito a trozos: un solo aviso, ya completo"
r "$(n peli.mp4)" 0 "vídeo de 450 MB: sin aviso"
r "$(n disco.img)" 1 "450 MB que no son vídeo: avisa que no se pudo analizar"

# Nombre con salto de línea: cuarentena y vuelta a su sitio exacto
raro=$'raro\nnombre.txt'
echo hola > "$TD/f/$raro"
"$ESC" --accion cuarentena "$TD/f/$raro" >/dev/null
q=$(find "$HOME/Cuarentena" -name '*raro*' ! -name '*.info' -print -quit)
"$ESC" --accion restaurar "$q" >/dev/null
r "$(cat "$TD/f/$raro" 2>/dev/null)" hola "nombre con salto de línea: vuelve a su sitio exacto"

# Las traducciones tienen todos los textos y los mismos huecos que el español
declare -A T
. "$DIR/idiomas/es"
declare -A ES
for k in "${!T[@]}"; do ES[$k]=${T[$k]}; done
for l in "$DIR"/idiomas/*; do
	unset T; declare -A T; mal=""
	# shellcheck disable=SC1090
	. "$l"
	for k in "${!ES[@]}"; do
		[ "$(grep -o '%[sd%]' <<< "${ES[$k]}" | tr -d '\n')" = "$(grep -o '%[sd%]' <<< "${T[$k]-FALTA}" | tr -d '\n')" ] || mal+=" $k"
	done
	if [ -z "$mal" ] && [ ${#T[@]} -eq ${#ES[@]} ]; then
		echo "ok    idioma ${l##*/}: ${#T[@]} textos"
	else
		echo "FALLO idioma ${l##*/}:$mal"; fallos=$((fallos + 1))
	fi
done

echo "$fallos fallos"
[ $fallos -eq 0 ]
