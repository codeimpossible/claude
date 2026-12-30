#!/bin/bash
# Block private networks, then run the given command as the unprivileged "claude" user.
# Any failure stops the container, so Claude never starts without the firewall.
set -euo pipefail

# Optional, both comma-separated IPv4 lists:
#   EXTRA_BLOCKED_CIDRS  public ranges your company uses internally
#   INTERNAL_DNS         internal resolvers to allow, on port 53 only
extra="${EXTRA_BLOCKED_CIDRS:-}"
dns="${INTERNAL_DNS:-}"

dns_rules=""
if [[ -n "$dns" ]]; then
    dns_rules="ip daddr { $dns } udp dport 53 accept
        ip daddr { $dns } tcp dport 53 accept"
fi

# Only this table is touched: flushing the whole ruleset would break Docker's own DNS.
if ! nft -f - <<NFT
table inet claude_egress {
    set blocked {
        type ipv4_addr
        flags interval
        auto-merge
        elements = {
            0.0.0.0/8,          # "this" network
            10.0.0.0/8,         # private
            100.64.0.0/10,      # carrier NAT, Tailscale
            169.254.0.0/16,     # link-local, cloud metadata
            172.16.0.0/12,      # private, Docker networks and the host
            192.0.0.0/24,       # reserved
            192.168.0.0/16,     # private, Docker Desktop host
            198.18.0.0/15,      # benchmarking
            224.0.0.0/4,        # multicast
            # reserved and broadcast, then any extra ranges
            240.0.0.0/4${extra:+, $extra}
        }
    }

    chain output {
        type filter hook output priority filter; policy accept;
        oifname "lo" accept
        meta nfproto ipv6 reject
        $dns_rules
        ip daddr @blocked reject
    }

    chain input {
        type filter hook input priority filter; policy drop;
        iifname "lo" accept
        ct state established,related accept
    }
}
NFT
then
    echo "Firewall could not be loaded, so Claude was not started." >&2
    echo "Start this container with: docker compose run --rm claude" >&2
    exit 1
fi

export HOME=/home/claude USER=claude LOGNAME=claude

gh extension list | grep "github/gh-stack" -q
if [ $? -eq 1 ]; then
    echo "Installing gh-stack extension and skill..."
    gh extension install github/gh-stack && gh skill install github/gh-stack
fi

exec setpriv --reuid=claude --regid=claude --init-groups \
    --inh-caps=-all --bounding-set=-all --no-new-privs -- "$@"
