#!/bin/bash
set -euo pipefail

RPC_WAIT_SECONDS="${RPC_WAIT_SECONDS:-60}"
READY_FILE=/run/nymvpn-ready

rm -f "$READY_FILE"

entry_gateway_args=()
exit_gateway_args=()

if [ -n "${ENTRY_GATEWAY_COUNTRY:-}" ]; then
  entry_gateway_args=(--entry-country "$ENTRY_GATEWAY_COUNTRY")
  echo "Using entry gateway by country: ${ENTRY_GATEWAY_COUNTRY}."
elif [ -n "${ENTRY_GATEWAY_ID:-}" ]; then
  entry_gateway_args=(--entry-id "$ENTRY_GATEWAY_ID")
  echo "Using entry gateway by ID."
else
  echo "Set either ENTRY_GATEWAY_ID or ENTRY_GATEWAY_COUNTRY." >&2
  exit 1
fi

if [ -n "${EXIT_GATEWAY_COUNTRY:-}" ]; then
  exit_gateway_args=(--exit-country "$EXIT_GATEWAY_COUNTRY")
  echo "Using exit gateway by country: ${EXIT_GATEWAY_COUNTRY}."
elif [ -n "${EXIT_GATEWAY_ID:-}" ]; then
  exit_gateway_args=(--exit-id "$EXIT_GATEWAY_ID")
  echo "Using exit gateway by ID."
else
  echo "Set either EXIT_GATEWAY_ID or EXIT_GATEWAY_COUNTRY." >&2
  exit 1
fi

supervisord -c /etc/supervisor/supervisord.conf

echo "Waiting for authenticated nym-vpnd RPC access..."
last_error=/tmp/nym-vpnc-info.err
for attempt in $(seq 1 "$RPC_WAIT_SECONDS"); do
  if /usr/bin/nym-vpnc info >/tmp/nym-vpnc-info.out 2>"$last_error"; then
    echo "nym-vpnd RPC is available."
    break
  fi

  if [ "$attempt" -eq "$RPC_WAIT_SECONDS" ]; then
    echo "nym-vpnd RPC did not become available after ${RPC_WAIT_SECONDS}s." >&2
    cat "$last_error" >&2 || true
    exit 1
  fi

  sleep 1
done

/usr/bin/nym-vpnc lan set allow

if [ ! -f /var/lib/nym-vpnd/mainnet/mnemonic.json ] && \
   [ ! -f /var/lib/nym-vpnd/mainnet/access_code.json ]; then
  if [ -z "${MNEMONIC_SECRET:-}" ]; then
    echo "MNEMONIC_SECRET is required when no persisted NymVPN account state exists." >&2
    exit 1
  fi

  /usr/bin/nym-vpnc account set "$MNEMONIC_SECRET"
fi

/usr/bin/nym-vpnc tunnel set --two-hop on
/usr/bin/nym-vpnc gateway set "${entry_gateway_args[@]}" "${exit_gateway_args[@]}"
/usr/bin/nym-vpnc connect --wait

touch "$READY_FILE"
echo "NymVPN tunnel is connected; SOCKS5 services may start."

exec tail -F /var/log/vpnd.log
