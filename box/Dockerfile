# A computer for oracles in one container: herdr, Claude Code and a way in by ssh, so that Oracle One and Oracle Desk show who works in it.
# Nobody's keys or tokens are in the image. What an oracle keeps lies in the volume on /home/oracle.
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8 LC_ALL=C.UTF-8
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl git jq python3 python3-yaml perl ripgrep less nano procps openssh-server openssh-client tini tzdata unzip xz-utils \
 && find /var/lib/apt/lists -mindepth 1 -delete && find /etc/ssh -name "ssh_host_*" -delete
RUN userdel -r ubuntu 2>/dev/null || true; useradd -m -u 1000 -s /bin/bash oracle
# keys only, this one account only, no tunnels
RUN mkdir -p /run/sshd /etc/ssh/keys && printf '%s\n' 'HostKey /etc/ssh/keys/ssh_host_ed25519_key' 'AuthorizedKeysFile /etc/ssh/keys/authorized_keys' \
      'PasswordAuthentication no' 'KbdInteractiveAuthentication no' 'PermitRootLogin no' 'AllowUsers oracle' 'MaxSessions 30' \
      'AllowTcpForwarding no' 'X11Forwarding no' 'AllowAgentForwarding no' 'PrintMotd no' > /etc/ssh/sshd_config.d/oracle-box.conf
RUN echo 'PATH="/home/oracle/.local/bin:/usr/local/bin:/usr/bin:/bin"' > /etc/environment

USER oracle
WORKDIR /home/oracle
ENV PATH=/home/oracle/.local/bin:/usr/local/bin:/usr/bin:/bin
RUN curl -fsSL https://herdr.dev/install.sh | sh
RUN curl -fsSL https://claude.ai/install.sh | bash
# herdr's hook tells which conversation runs in which pane: without it the apps cannot show anybody
RUN mkdir -p ~/.claude && herdr integration install claude && herdr integration status | grep -q '^claude: current'
RUN printf '%s\n' '# the token of `box.sh token`, when there is one' '[ -s ~/.config/oracle-box/token ] && export CLAUDE_CODE_OAUTH_TOKEN="$(cat ~/.config/oracle-box/token)"' >> ~/.bashrc

USER root
COPY start.sh /usr/local/bin/oracle-box-start
COPY first.sh /usr/local/bin/oracle-box-first
COPY team.py /usr/local/bin/oracle-box-team
RUN chmod 755 /usr/local/bin/oracle-box-start /usr/local/bin/oracle-box-first /usr/local/bin/oracle-box-team
EXPOSE 22
HEALTHCHECK --interval=15s --timeout=5s --start-period=40s --start-interval=2s CMD pgrep -x sshd > /dev/null && su oracle -c 'herdr session list' | grep -q running
ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/oracle-box-start"]
