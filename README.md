# MERIDIAN RWA

On-chain risk pool for tokenized real-world assets.

> Testnet MVP. Contracts are not audited. This is not insurance in the legal sense,
> does not cover market risk, and is limited to professional participants.

## What it does

Tokenization inserts a wrapper between the owner and the asset: issuer, smart contract,
custodian, appraiser, registry. MERIDIAN covers the failure modes of that wrapper:

1. Legal defect - the token is not recognized, title did not transfer, SPV is misconfigured.
2. Issuer refusal - redemption or buyback is not executed.
3. Contract failure - a bug in the tokenization contract or loss of access.
4. Key theft - unauthorized transfer at the custodian, platform or holder.
5. Valuation error - the token value diverges from the appraised value.

Investors supply USDC/USDG into an ERC-4626 vault with senior, mezzanine and junior
tranches. Policies are ERC-721 tokens. Claims are paid from the junior tranche after
KYC, a 2-of-3 officer approval and a timelock.

## Status

Robinhood Chain testnet, chainId 46630, gas in ETH. Full address book:
`deployments/robinhood-testnet.json`.

Ten active contracts are deployed; two earlier claim contracts (v1 and v2) remain on chain but are inactive. Three policies were issued. One claim was executed on a
local fork: $1.2M gross loss, 25% deductible, 10% co-insurance, $630,000 paid out.

| Contract | Address |
|---|---|
| MockUSDG | 0x049c02cc9893Bc09e897256575C3AD0Ba5AAA1aF |
| Senior vault | 0xA173C79b06aE502907ea8B02CFfbD4D56EF7D67E |
| Mezz vault | 0xB99b204BE8a93a6BBBE1D99e262d8748a2146928 |
| Junior vault | 0x8785F70c494713898D0a6212Fd5dad8377920520 |
| PolicyNFT | 0xA3396F1B4accCde7f148963A741d87527899BaD3 |
| ValuationOracle | 0x35B8c596C03bB2c5b99c300E57E4dA7DFcBf6aea |
| Underwriting | 0x2F4d6B9d58cca35FcD5Db1a250DC360a15eB6997 |
| PricingEngine | 0xe28e35440416966812aB005EfF0943a3b4AaaE3c |
| KYC | 0xBe9861a0EEA1A414F7deFc51c978C49552Bd6AeA |
| ClaimsV3 | 0x0FC9D2b1c6EaaEF12750867BD014Bd7BC3828D18 |

## Products

| ID | Product | Base rate | Co-insurance | Waiting |
|---|---|---|---|---|
| 1 | Legal defect | 1.5% | 5% | 30 days |
| 2 | Issuer refusal | 3.0% | 5% | 30 days |
| 3 | Contract failure | 3.5% | 10% | 30 days |
| 4 | Key theft | 2.0% | 5% | 30 days |
| 5 | Valuation error | 2.0% | 10% | 30 days |
| 6 | Starter, no audit | 7.0% | 15% | 90 days |

Excluded: physical loss of the asset, market price decline, insider or admin key,
known unpatched vulnerabilities, defects known at issuance.

## Pricing

```
premium = limit x base rate x tier multiplier x deductible multiplier x term
```

| Tier | Score | Multiplier | Guideline limit | Typical deductible |
|---|---|---|---|---|
| A | 80-100 | 0.75x | 70% of valuation | 10% |
| B | 60-79 | 1.0x | 50% of valuation | 15% |
| C | 40-59 | 1.3x | 30% of valuation | 20% |
| D | below 40 | declined | - | - |

Guideline limits and typical deductibles are underwriting policy applied off-chain. On-chain the contracts enforce only product min/max limits and the deductible chosen at issuance.


Deductible is chosen at issuance and is not enforced by tier; higher deductible lowers the premium. Multiplier: 5% -> 1.0, 10% -> 0.8, 15% -> 0.7, 20% -> 0.6, 25% -> 0.5.
Minimum premium is $25,000.

## Claims

1. KYC - the claimant must be an attested CEO in the KYC registry.
2. Checks - policy active, waiting period over, loss above the deductible.
3. Math - payout = (grossLoss - deductible) x (1 - coInsurance), capped at limit - deductible.
4. Approvals - 2 of 3 officers, each signature on-chain.
5. Timelock - 7 days for disputes.
6. Payout - from the junior vault; the policy becomes Claimed.
7. Guard - a second approved claim on the same policy reverts.

Example: $2M policy, 25% deductible, 10% co-insurance, $1.2M loss -> $630,000 payout.

## Quick start

```bash
forge install OpenZeppelin/openzeppelin-contracts@v5.1.0 --no-commit
forge install foundry-rs/forge-std --no-commit
cp .env.example .env
forge build
forge test -vv
```

## Deploy

```bash
forge script script/Deploy.s.sol:Deploy --rpc-url "$RH_RPC" --private-key "$PRIVATE_KEY" --broadcast
```

Migration to ClaimsV3, which adds KYC, the double-claim guard and grossLoss semantics:

```bash
forge script script/DeployClaimsV3.s.sol:DeployClaimsV3 --rpc-url "$RH_RPC" --private-key "$PRIVATE_KEY" --broadcast
```

The migration sets product terms, officers, threshold and timelock, registers ClaimsV3 as
a PolicyNFT manager and switches the junior vault controller in one run.

## Stylus

The Rust/WASM pricing engine builds at 10.5 KB but cannot be activated on Robinhood Chain:
Stylus activation is paused network-wide, so ArbWasm.codehash reverts and
cargo stylus check fails in its pre-check. Pricing uses the Solidity PricingEngine behind
the same IPricingEngine interface, so switching later is one setPricingEngine call.
Details: docs/stylus-status.md.

## Security

- Not audited. Do not use with real funds.
- .env is git-ignored; never commit private keys.
- MockUSDG has an open mint and exists for testnet only.
- Roles are EOAs; production requires a multisig and a timelock.

## Roadmap

1. PolicyNFTV2: freeze deductible, co-insurance and waiting period inside the policy.
2. Audit of Solidity and Rust, differential tests for the pricing engine.
3. Live claim on testnet without a fork.
4. Fronting or license, institutional distribution.