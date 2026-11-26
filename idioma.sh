# shellcheck shell=bash
# Carga los textos de Escaner. El idioma sale de idioma= en
# ~/.config/escanear/ajustes y, si no hay, del sistema. Si no está entre los
# que hay, en español. Se carga primero el español para que cualquier texto
# que falte en una traducción salga en español y no vacío.
#   t clave [datos...]   escribe el texto con los datos en los %s

declare -gA T
IDIOMAS="es en pt it fr de ru"

cargar_idioma() {
	local base=$1 cod
	cod=$(sed -n 's/^idioma=//p' "$HOME/.config/escanear/ajustes" 2>/dev/null | tail -1)
	[ -n "$cod" ] || cod=${LANGUAGE%%:*}
	[ -n "$cod" ] || cod=${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}
	cod=${cod%%[_.@]*}
	[[ " $IDIOMAS " == *" $cod "* ]] || cod=es
	# shellcheck source=idiomas/es
	. "$base/idiomas/es"
	# shellcheck disable=SC1090
	[ "$cod" != es ] && . "$base/idiomas/$cod"
	# shellcheck disable=SC2034  # lo usa la ventana de idiomas
	IDIOMA=$cod
}

t() {
	local f=${T[$1]-$1}
	shift
	# shellcheck disable=SC2059  # el formato es el texto traducido
	printf -- "$f" "$@"
}
