# Use Debian Bookworm as the base image
FROM debian:bookworm-slim

LABEL maintainer="me <me@me.me>"
LABEL name="nymvpn-debian"
LABEL version="latest"

# Install needed packages.
RUN apt-get update \
  && apt-get install -y --no-install-recommends \
    lsb-release \
    apt-transport-https \
    ca-certificates \
    wget \
    curl \
    gnupg \
    procps \
    iproute2 \
    net-tools \
    tini \
    dbus \
    polkitd \
    supervisor \
  && rm -rf /var/lib/apt/lists/*

RUN wget https://apt.nymtech.net/pool/main/n/nym-repo-setup/nym-repo-setup_1.0.1_amd64.deb -O /tmp/nym-repo-setup_1.0.1_amd64.deb
RUN dpkg -i /tmp/nym-repo-setup_1.0.1_amd64.deb
RUN apt-get update \
  && apt-get install -y nym-vpnc nym-vpnd \
  && rm -rf /var/lib/apt/lists/* \
  && rm -f /tmp/nym-repo-setup_1.0.1_amd64.deb

# https://nym.com/docs/developers/nymvpncli
# Configurations are stored in /etc/nym. State stored between runs (keys, mnemonic, etc) are stored in /var/lib/nym-vpnd

VOLUME ["/etc/nym", "/var/lib/nym-vpnd", "/var/log"]

COPY supervisord.conf /etc/supervisor/supervisord.conf
COPY polkit/com.nymvpn.vpnd.unix-access.policy /usr/share/polkit-1/actions/com.nymvpn.vpnd.unix-access.policy
COPY polkit/10-nymvpn-docker.rules /etc/polkit-1/rules.d/10-nymvpn-docker.rules
COPY start-nymvpn-stack.sh /usr/local/bin/start-nymvpn-stack.sh

RUN mkdir -p /run/dbus \
  && chmod 0644 /usr/share/polkit-1/actions/com.nymvpn.vpnd.unix-access.policy \
  && chmod 0644 /etc/polkit-1/rules.d/10-nymvpn-docker.rules \
  && chmod 0755 /usr/local/bin/start-nymvpn-stack.sh

ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["/usr/local/bin/start-nymvpn-stack.sh"]
