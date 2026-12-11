#!/bin/sh
set -eu

IPT=/usr/sbin/iptables
$IPT -w -S DOCKER-USER >/dev/null

$IPT -w -N PP_MEDIA_BACKENDS 2>/dev/null || true

add_rule() {
    chain="$1"
    shift
    $IPT -w -C "$chain" "$@" 2>/dev/null || $IPT -w -A "$chain" "$@"
}

add_rule PP_MEDIA_BACKENDS -m conntrack --ctstate ESTABLISHED,RELATED -j RETURN

for port in 9000 8096 8081 8082; do
    add_rule PP_MEDIA_BACKENDS -p tcp -s 10.20.27.191 \
        -m conntrack --ctorigdst 10.20.27.192 --ctorigdstport "$port" -j RETURN
done

for port in 9000 8096 8081 8082; do
    add_rule PP_MEDIA_BACKENDS -p tcp \
        -m conntrack --ctorigdst 10.20.27.192 --ctorigdstport "$port" -j DROP
done

add_rule PP_MEDIA_BACKENDS -j RETURN
$IPT -w -C DOCKER-USER -j PP_MEDIA_BACKENDS 2>/dev/null ||
    $IPT -w -I DOCKER-USER 1 -j PP_MEDIA_BACKENDS
