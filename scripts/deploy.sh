#!/usr/bin/env bash
# MERIDIAN RWA — деплой на Robinhood Chain testnet.
set -euo pipefail

if [[ ! -f .env ]]; then
  echo "Ошибка: нет .env. Скопируй .env.example в .env и заполни." >&2
  exit 1
fi

set -a
# shellcheck disable=SC1091
source .env
set +a

: "${RH_RPC:?RH_RPC не задан}"
: "${PRIVATE_KEY:?PRIVATE_KEY не задан}"

if [[ "$RH_RPC" == *"CHANGE_ME"* ]]; then
  echo "Ошибка: RH_RPC всё ещё CHANGE_ME." >&2
  exit 1
fi

echo "== 1/2 Solidity: контракты и настройка =="
forge script script/Deploy.s.sol:Deploy \
  --rpc-url "$RH_RPC" \
  --private-key "$PRIVATE_KEY" \
  --broadcast

echo "== 2/2 Stylus: движок цены =="
cd stylus/pricing-engine
cargo stylus check --endpoint "$RH_RPC"
cargo stylus deploy --endpoint "$RH_RPC" --private-key "$PRIVATE_KEY"

echo "Готово. Скопируй адрес Stylus-контракта и подключи его:"
echo "cast send <UNDERWRITING> \"setPricingEngine(address)\" <STYLUS_ADDR> --rpc-url \$RH_RPC --private-key \$PRIVATE_KEY"
