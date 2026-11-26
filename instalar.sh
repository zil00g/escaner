#!/bin/bash
# Instala Escaner. Desde la carpeta del código:
#   sudo ./instalar.sh
# Si falta algo, como ClamAV o YARA, pregunta y lo instala con apt. Lo del
# sistema va a /opt/escanear y /usr/local. La vigilancia y la opción de
# Nautilus se instalan para quien haya lanzado sudo.
set -e

DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=idioma.sh
. "$DIR/idioma.sh"
cargar_idioma "$DIR"
[ "$(id -u)" = 0 ] || { t i_sudo ./instalar.sh; echo; exit 1; }

USUARIO=${SUDO_USER:-}
[ -z "$USUARIO" ] && [ -n "$PKEXEC_UID" ] && USUARIO=$(id -nu "$PKEXEC_UID")

# Programa que hace falta y paquete de Debian que lo trae
NECESARIOS="clamdscan:clamav-daemon freshclam:clamav-freshclam yara:yara yarac:yara
jq:jq inotifywait:inotify-tools notify-send:libnotify-bin zenity:zenity curl:curl
python3:python3 unzip:unzip xdg-user-dir:xdg-user-dirs gpg:gnupg"

faltan=()
for p in $NECESARIOS; do
	command -v "${p%%:*}" >/dev/null || faltan+=("${p#*:}")
done
mapfile -t faltan < <(printf '%s\n' "${faltan[@]}" | sort -u | grep .)

if [ ${#faltan[@]} -gt 0 ]; then
	t i_faltan "${faltan[*]}"; echo
	if ! command -v apt-get >/dev/null; then
		t i_otra_distro; echo
		exit 1
	fi
	read -rp "$(t i_instalo) " r
	case "${r,,}" in n|no|н|нет|nein|non) exit 1 ;; esac
	apt-get update
	apt-get install -y "${faltan[@]}"
fi

if ! command -v tor >/dev/null && command -v apt-get >/dev/null; then
	read -rp "$(t i_tor) " r
	case "${r,,}" in s|si|sí|y|yes|j|ja|o|oui|д|да) apt-get install -y tor ;; esac
fi

install -d -m 0755 /opt/escanear /opt/escanear/idiomas
install -m 0755 "$DIR/escanear" "$DIR/escanear-gui" "$DIR/actualizar" /opt/escanear/
install -m 0644 "$DIR/escanear.svg" "$DIR/idioma.sh" "$DIR/clave-zil00g.asc" /opt/escanear/
install -m 0644 "$DIR"/idiomas/* /opt/escanear/idiomas/
ln -sf /opt/escanear/escanear /usr/local/bin/escanear
install -D -m 0755 "$DIR/sistema/update-yara-forge" /usr/local/sbin/update-yara-forge
install -m 0644 "$DIR/sistema/update-yara-forge.service" "$DIR/sistema/update-yara-forge.timer" /etc/systemd/system/
install -D -m 0644 "$DIR/sistema/escanear.desktop" /usr/local/share/applications/escanear.desktop

systemctl daemon-reload
systemctl enable --now clamav-daemon.service clamav-freshclam.service update-yara-forge.timer
t i_yara; echo
systemctl start update-yara-forge.service || { t i_yara_mal; echo; }
/opt/escanear/actualizar >/dev/null 2>&1 || true

if [ -n "$USUARIO" ] && [ "$USUARIO" != root ]; then
	casa=$(getent passwd "$USUARIO" | cut -d: -f6)
	runuser -u "$USUARIO" -- install -D -m 0644 "$DIR/sistema/escanear-descargas.service" \
		"$casa/.config/systemd/user/escanear-descargas.service"
	runuser -u "$USUARIO" -- install -D -m 0755 "$DIR/sistema/nautilus-escanear" \
		"$casa/.local/share/nautilus/scripts/Escaner"
	echo
	t i_vigilar "$USUARIO"; echo
	echo "  systemctl --user enable --now escanear-descargas.service"
fi

echo
t i_listo; echo
