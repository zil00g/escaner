# Escaner

[Español](README.md)

A few years ago a well-known antivirus stopped supporting Linux. I
started using monitoring scripts that worked alongside ClamAV and I kept
improving them over time. This isn't an antivirus, not even close, but
for me it's been enough to cover the gaps that were making me uneasy.

They're simple scripts that use ClamAV on one side and YARA on the
other. You can also use the APIs of several open source intelligence
services and there's even an anonymous mode that only uses the sources
that don't need a key and goes out through the Tor network. I'm sharing
it in case it's useful to someone else like it is to me.

![Escaner menu](capturas/en/menu.png)

Escaner watches the folder you point it at, usually the downloads one.
Every new file gets scanned with ClamAV and with the YARA rules from
YARA Forge, and it also looks inside archives. It's best to point it at
the folder where most of your files get downloaded.

When something looks wrong it shows a notification with the reason and
the site the file was downloaded from. From there you choose to send it
to quarantine or to the trash or to ignore it. Escaner never deletes or
moves anything on its own.

![Malware notification](capturas/en/aviso.png)

It only looks at the files that land in the watched folders and where
it helps most is with Windows and Office malware or with scripts and
Android apps before opening or forwarding them. It has its limits. It
doesn't scan files over 400 MB and ClamAV needs close to 1 GB of memory.
It's tested on Debian and Ubuntu.

Out of the box it works offline and only uses ClamAV and YARA, so
nothing leaves the computer. In Settings you can turn on the online
lookups and then it asks VirusTotal and other open sources about the
hash and URLhaus about the download site. The file itself is never
sent. There's also the anonymous mode, which only asks CIRCL and OTX and
always over Tor. In that mode it doesn't use any key even if they're
set.

![Online lookup settings](capturas/en/online.png)

To install it:

```
git clone https://github.com/zil00g/escaner.git
cd escaner
sudo ./instalar.sh
systemctl --user enable --now escanear-descargas.service
```

The installer checks what's missing and asks before installing it from
the Debian and Ubuntu repositories. The YARA Forge rules download
themselves every week. To remove it there's sudo ./desinstalar.sh.

The anonymous mode needs Tor:

```
sudo apt install tor
sudo systemctl enable --now tor
```

fangfrisch is also recommended. It adds the SaneSecurity and URLhaus
signatures to ClamAV among others:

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

The keys for the online sources are free and go in the
~/.config/escanear folder. Each one in its own file:

```
vt-api-key        VirusTotal
abusech-api-key   MalwareBazaar, ThreatFox and URLhaus
otx-api-key       AlienVault OTX
osm-api-key       OpenSourceMalware
```

If a key is missing that source is skipped.

Once it's installed it works on its own. From the menu you can scan
files or folders and look at the quarantine or the settings. You can
also use it with a right click in Nautilus or from the terminal:

```
escanear report.pdf
escanear --online ~/Downloads/suspicious.zip
```

![Scan results](capturas/en/resultado.png)

It comes in seven languages and picks up the system one.

The quarantine keeps the files with no permissions at all in
~/Cuarentena next to a note with where they came from and why they were
flagged. They can be put back where they were at any time.

![Quarantine](capturas/en/cuarentena.png)

What it keeps can only be read by the user. New versions are only looked
for when you ask and are only installed if they're signed with the GPG
key that identifies the published Escaner.

To try it without real malware there's pruebas/probar.sh, which uses
EICAR and a YARA rule of its own.

GPL version 3 or later. See [LICENSE](LICENSE).
