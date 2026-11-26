# Escaner

[English](README.en.md)

Hace unos años un famoso antivirus dejó de ofrecer servicio a sistemas
Linux. Empecé a usar scripts de monitorización que convivían con ClamAV y
los fui evolucionando. Esto no es ningún antivirus ni mucho menos pero
para mí ha sido suficiente para suplir carencias que me generaban
inquietud.

Son scripts sencillos que usan por un lado ClamAV y por otro lado YARA.
Además se pueden usar las APIs de varios servicios de inteligencia en
fuentes abiertas e incluso hay un modo anónimo que solo usa las fuentes
que no piden clave y sale por la red Tor. Lo comparto por si a alguien
le sirve igual que a mí.

![Menú de Escaner](capturas/es/menu.png)

Escaner vigila la carpeta que se le indique, normalmente la de
descargas. Cada archivo nuevo lo analiza con ClamAV y con las reglas
YARA de YARA Forge y también mira dentro de los comprimidos. Conviene
ponerlo en la carpeta donde se descargan casi todos los archivos.

Cuando algo no cuadra muestra un aviso con el motivo y la web de donde
se descargó el archivo. Ahí se elige si va a la cuarentena o a la
papelera o si se ignora. Escaner nunca borra ni mueve nada por su
cuenta.

![Aviso de malware](capturas/es/aviso.png)

Solo mira los archivos que llegan a las carpetas vigiladas y donde más
sirve es con malware de Windows y Office o con scripts y aplicaciones de
Android antes de abrirlos o reenviarlos. Tiene sus límites. No analiza
archivos de más de 400 MB y ClamAV necesita cerca de 1 GB de memoria.
Está probado en Debian y Ubuntu.

De serie funciona sin conexión y solo usa ClamAV y YARA, así que no sale
nada del equipo. En Ajustes se pueden activar las consultas online y
entonces pregunta por el hash a VirusTotal y otras fuentes abiertas y
por la web de descarga a URLhaus. El archivo nunca se manda. También
está el modo anónimo, que solo pregunta a CIRCL y OTX y siempre por Tor.
En ese modo no usa ninguna clave aunque estén puestas.

![Ajustes de las consultas online](capturas/es/online.png)

Para instalarlo:

```
git clone https://github.com/zil00g/escaner.git
cd escaner
sudo ./instalar.sh
systemctl --user enable --now escanear-descargas.service
```

El instalador comprueba lo que falta y pregunta antes de instalarlo
desde los repositorios de Debian y Ubuntu. Las reglas de YARA Forge se
descargan solas cada semana. Para quitarlo está sudo ./desinstalar.sh.

El modo anónimo necesita Tor:

```
sudo apt install tor
sudo systemctl enable --now tor
```

También es recomendable fangfrisch, que añade a ClamAV las firmas de
SaneSecurity y URLhaus entre otras:

```
sudo apt install fangfrisch
sudo tee /etc/fangfrisch.conf <<'EOF'
[DEFAULT]
db_url = sqlite:////var/lib/fangfrisch/db.sqlite
local_directory = /var/lib/clamav
max_size = 10MB
on_update_exec = clamdscan --reload
on_update_timeout = 60

[sanesecurity]
enabled = yes

[urlhaus]
enabled = yes
EOF
sudo install -d -o clamav -g clamav /var/lib/fangfrisch
sudo -u clamav fangfrisch --conf /etc/fangfrisch.conf initdb
sudo systemctl enable --now fangfrisch.timer
```

Las claves de las fuentes online son gratuitas y van en la carpeta
~/.config/escanear. Cada una en su fichero:

```
vt-api-key        VirusTotal
abusech-api-key   MalwareBazaar, ThreatFox y URLhaus
otx-api-key       AlienVault OTX
osm-api-key       OpenSourceMalware
```

Si falta una clave esa fuente se salta.

Una vez instalado funciona solo. Desde el menú se pueden analizar
archivos o carpetas y ver la cuarentena o los ajustes. También se puede
usar con el botón derecho en Nautilus o desde la terminal:

```
escanear informe.pdf
escanear --online ~/Descargas/sospechoso.zip
```

![Resultado de un análisis](capturas/es/resultado.png)

Está en siete idiomas y coge el del sistema.

La cuarentena guarda los archivos sin ningún permiso en ~/Cuarentena
junto a una ficha de dónde venían y por qué se detectaron. Se pueden
devolver a su sitio en cualquier momento.

![Cuarentena](capturas/es/cuarentena.png)

Lo que guarda solo lo puede leer el usuario. Las versiones nuevas solo
se buscan cuando se pide y solo se instalan si vienen firmadas con la
clave GPG que identifica al Escaner publicado.

Para probarlo sin malware de verdad está pruebas/probar.sh, que usa
EICAR y una regla YARA propia.

Licencia GPL versión 3 o posterior. Ver [LICENSE](LICENSE).
