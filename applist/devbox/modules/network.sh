DESC="ping, dig, nc, mtr, tcpdump, nmap, ssh ..."
DEPS="base"
mod_install() {
  install_group "Networking tools" \
    iputils-ping telnet traceroute bind9-dnsutils netcat-openbsd curl \
    mtr-tiny whois socat tcpdump iproute2 net-tools openssh-client nmap
}
