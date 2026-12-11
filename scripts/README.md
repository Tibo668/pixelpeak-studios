# scripts/

| Script | VM | Doel | Installatie |
|---|---|---|---|
| [`game01/pp-docker-user.sh`](game01/pp-docker-user.sh) | game01 | `DOCKER-USER` → chain `PP-GAME01`: kaartbackend 8083 alleen vanaf 10.20.27.191 (LOG + DROP) | `/usr/local/sbin/`, chmod 750 |
| [`game01/pp-docker-user.service`](game01/pp-docker-user.service) | game01 | systemd-unit die het script na elke Docker-(her)start uitvoert (persistent na een reboot) | `/etc/systemd/system/`, `enable --now` |
| [`media01/docker-user-firewall.sh`](media01/docker-user-firewall.sh) | media01 | `DOCKER-USER` → chain `PP_MEDIA_BACKENDS`: 9000, 8096, 8081 en 8082 alleen vanaf 10.20.27.191 (RETURN), van elders DROP; bestaande verbindingen mogen door (M5) | `/usr/local/sbin/`, chmod 750 |
| [`media01/docker-user-firewall.service`](media01/docker-user-firewall.service) | media01 | systemd-unit die het script na `docker.service` uitvoert (persistent na een reboot) | `/etc/systemd/system/`, `enable --now` |

Waarom `DOCKER-USER` en niet de host-firewall: zie [zones-access-matrix.md](../docs/network/zones-access-matrix.md) §5.
