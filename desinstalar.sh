#!/bin/bash
# Desinstala Escaner:
#   sudo ./desinstalar.sh
# No toca tu cuarentena, tus ajustes ni tus claves, ni desinstala ClamAV o
# YARA, que pueden usar otros programas. Al final dice dónde están por si
# quieres borrarlos a mano.

DIR=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=idioma.sh
. "$DIR/idioma.sh"
cargar_idioma "$DIR"
[ "$(id -u)" = 0 ] || { t i_sudo ./desinstalar.sh; echo; exit 1; }
USUARIO=${SUDO_USER:-}

if [ -n "$USUARIO" ] && [ "$USUARIO" != root ]; then
	casa=$(getent passwd "$USUARIO" | cut -d: -f6)
	uid=$(id -u "$USUARIO")
	runuser -u "$USUARIO" -- env XDG_RUNTIME_DIR="/run/user/$uid" \
		systemctl --user disable --now escanear-descargas.service 2>/dev/null
	rm -f "$casa/.config/systemd/user/escanear-descargas.service" \
		"$casa/.local/share/nautilus/scripts/Escaner" "$casa/.local/share/nautilus/scripts/Escanear con Escaner"
fi

systemctl disable --now update-yara-forge.timer 2>/dev/null
rm -f /etc/systemd/system/update-yara-forge.service /etc/systemd/system/update-yara-forge.timer \
	/usr/local/sbin/update-yara-forge /usr/local/bin/escanear \
	/usr/local/share/applications/escanear.desktop
rm -rf /opt/escanear
systemctl daemon-reload

t d_listo; echo
echo "  ~/Cuarentena, ~/.config/escanear, ~/.local/state/escanear"
echo "  /var/lib/yara-forge, /var/lib/escanear"
