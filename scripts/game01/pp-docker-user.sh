#!/bin/sh
# PixelPeak game01 - DOCKER-USER (MAP-03)
# Kaartbackend 10.20.27.193:8083 alleen bereikbaar vanaf edge01 (10.20.27.191).
# Installatie: sudo install -m 750 pp-docker-user.sh /usr/local/sbin/pp-docker-user.sh
# Idempotent: de eigen chain wordt geleegd en opnieuw gevuld; regels van Docker/Tailscale blijven ongemoeid.
set -eu
IPT=/usr/sbin/iptables
$IPT -N PP-GAME01 2>/dev/null || $IPT -F PP-GAME01
# Match op de OORSPRONKELIJKE bestemming: in FORWARD is de DNAT naar het container-IP al gebeurd.
# --ctstate NEW: antwoordpakketten van de container (bron = container-IP) niet raken.
$IPT -A PP-GAME01 -p tcp -m conntrack --ctstate NEW --ctorigdst 10.20.27.193 --ctorigdstport 8083 ! -s 10.20.27.191 -m limit --limit 5/min -j LOG --log-prefix "pp-map-drop: "
$IPT -A PP-GAME01 -p tcp -m conntrack --ctstate NEW --ctorigdst 10.20.27.193 --ctorigdstport 8083 ! -s 10.20.27.191 -j DROP
$IPT -C DOCKER-USER -j PP-GAME01 2>/dev/null || $IPT -I DOCKER-USER 1 -j PP-GAME01
