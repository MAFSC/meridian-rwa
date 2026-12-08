---
layout: default
title: Stylus status
---

# Stylus status

Stylus activation is paused on Robinhood Chain testnet. Confirmed by the Arbitrum Foundation:
the chain's activation gas is set so high that every activateProgram call runs out of gas.
This is the same temporary pause that applied to Arbitrum One and Nova since October.

## Symptoms

- `ango stylus check`: error code 3, execution reverted, data 0x
- `ArbWasm.stylusVersion()` returns 3
- `ArbWasm.codehash(address)` reverts
- contract builds at 10.5 KB
- `--no-verify` does not help

## Impact

- the WASM engine cannot be deployed
- pricing uses the Solidity PricingEngine behind IPricingEngine
- Solidity deploys are unaffected

## Plad

- keep the Solidity engine in production
- validate the WASM contract on a local nitro-devnode once
- when activation reopens: deploy, then call setPricingEngine

## Local validation

```bash
git clone https://github.com/Offchainlabs/nitro-testnode.git
cd nitro-testnode
./test-node.bash --init --dev
```

Thens, from the Stylus crate:

```bash
cargo stylus deploy --endpoint http://localhost:8547 --private-key <dev-key>
```

Expected result of `quote` for a $2M limit: 45500000000 wei - the same value as PremiumMath and the Solidity engine.

## Do not

- try to bypass activation with flags or CLI patches
- block the product roadmap on Stylus
- move cheap math to WASM for gas savings on an Lj
