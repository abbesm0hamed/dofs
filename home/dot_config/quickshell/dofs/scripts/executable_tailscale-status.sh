#!/bin/bash
# Tailscale status snapshot shared by all shell bar outputs.
# Emits one JSON object; never changes Tailscale state.

set -u

if ! command -v tailscale >/dev/null 2>&1; then
    printf '%s\n' '{"available":false,"state":"unavailable","error":"Tailscale CLI is not installed"}'
    exit 0
fi

raw="$(timeout --kill-after=1s 5s tailscale status --json 2>/dev/null)"
if ! jq -e 'type == "object"' >/dev/null 2>&1 <<<"$raw"; then
    printf '%s\n' '{"available":true,"state":"unavailable","error":"Tailscaled is unavailable"}'
    exit 0
fi

if ! jq -c '
  def name:
    if ((.HostName // "") | length) > 0 then .HostName
    else ((.DNSName // "") | split(".")[0])
    end;
  def peer_list:
    (.Peer // {} | to_entries | map(.value));
  def ipv4_of:
    [(.TailscaleIPs // [])[] | select(test("\\."))][0] // "";
  def ipv6_of:
    [(.TailscaleIPs // [])[] | select(test(":"))][0] // "";
  peer_list as $peers
  | ($peers | map(select(.Online == true))) as $online
  | ($peers | map(select(.ExitNode == true)) | .[0]) as $exit
  | {
      available: true,
      state: ((.BackendState // "NoState") | ascii_downcase),
      backendState: (.BackendState // "NoState"),
      hostname: (.Self.HostName // ""),
      dnsName: ((.Self.DNSName // "") | rtrimstr(".")),
      ipv4: (.Self | ipv4_of),
      ipv6: (.Self | ipv6_of),
      tun: (.TUN // false),
      version: (.Version // ""),
      tailnet: (.CurrentTailnet.Name // ""),
      peersOnline: ($online | length),
      peersTotal: ($peers | length),
      onlinePeers: ($online | map(name) | sort_by(ascii_downcase) | .[0:8]),
      exitNode: (if $exit then ($exit | name) else "" end),
      exitNodeOptions: ($peers | map(select(.ExitNodeOption == true) | name) | sort_by(ascii_downcase)),
      health: ((.Health // []) | map(tostring) | .[0:3])
    }
' <<<"$raw"; then
    printf '%s\n' '{"available":true,"state":"unavailable","error":"Invalid Tailscale status"}'
fi
