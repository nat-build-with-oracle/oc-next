#!/bin/bash
# The box starts (root, under tini): its own ssh key, made once; who may come in; herdr, started again when it stops; and the first oracle.
set -euo pipefail
K=/etc/ssh/keys; [ -f $K/ssh_host_ed25519_key ] || ssh-keygen -q -t ed25519 -N '' -C "$(hostname)" -f $K/ssh_host_ed25519_key
install -m 644 -o root -g root /run/oracle-box/authorized_keys $K/authorized_keys
as() { su - oracle -c "export PATH=/home/oracle/.local/bin:/usr/local/bin:/usr/bin:/bin; $1"; }
( set +e; while :; do as 'exec herdr server >> ~/herdr.log 2>&1'; echo "herdr stopped, starts again"; sleep 3; done ) &
( set +e; as "BOX_ORACLE='${BOX_ORACLE:-me/first-oracle}' exec oracle-box-first" 2>&1 | sed -u 's/^/first: /' ) &
echo "ssh key of this box: $(ssh-keygen -lf $K/ssh_host_ed25519_key.pub | cut -d' ' -f2)"
exec /usr/sbin/sshd -D -e
