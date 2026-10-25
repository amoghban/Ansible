#!/usr/bin/env bash
# Check that every host can resolve and reach every other host, the internet,
# and (when sshd is present) SSH into the others.
set -uo pipefail
cd "$(dirname "$0")"

HOSTS=(master node1 node2 node3)
fail=0

check() {  # check <description> <command...>
    local desc=$1; shift
    if "$@" >/dev/null 2>&1; then
        printf '  [ OK ] %s\n' "$desc"
    else
        printf '  [FAIL] %s\n' "$desc"; fail=1
    fi
}

for src in "${HOSTS[@]}"; do
    echo "From $(docker exec "$src" hostname -f 2>/dev/null || echo "$src"):"
    for dst in "${HOSTS[@]}"; do
        [ "$src" = "$dst" ] && continue
        check "ping $dst.example.com" docker exec "$src" ping -c1 -W2 "$dst.example.com"
        if docker exec "$src" test -x /usr/bin/ssh && docker exec "$dst" test -x /usr/sbin/sshd; then
            check "ssh  $dst.example.com" docker exec "$src" ssh -o BatchMode=yes -o ConnectTimeout=5 "$dst.example.com" hostname
        fi
    done
    check "internet (ping 8.8.8.8)" docker exec "$src" ping -c1 -W3 8.8.8.8
    check "internet DNS + HTTPS (redhat.com)" docker exec "$src" curl -sSfI --max-time 10 https://www.redhat.com
done

echo "Ansible on master:"
check "ansible installed" docker exec master ansible --version
check "ansible all -m ping" docker exec master ansible all -m ping

if [ $fail -eq 0 ]; then echo "All checks passed."; else echo "Some checks failed."; exit 1; fi
