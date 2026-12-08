---
layout: default
title: MERIDIAN
---

# MERIDIAN

### On-chain risk pool for tokenized real-world assets

[Repository](https://github.com/MAFSC/meridian-rwa) · [Address book](https://github.com/MAFSC/meridian-rwa/blob/main/deployments/robinhood-testnet.json) · [Stylus status](stylus-status.html)

---

**Tokenization inserts a wrapper between the owner and the asset.** Issuer, smart contract, custodian, appraiser, registry. Each can fail, and today none of those failures is covered.

MERIDIAN is a capital pool, not an insurer. Investors supply stablecoins into an ERC-4626 vault with senior, mezzanine and junior tranches. The pool issues policies as ERC-721 tokens and settles claims by rules enforced in code.

## Five wrapper risks

| Product | What it covers | Base rate |
|---|---|---|
| Legal defect | token not recognized, title did not transfer | 1.5% |
| Issuer refusal | redemption or buyback not executed | 3.0% |
| Contract failure | tokenization bug, loss of access | 3.5% |
| Key theft | unauthorized transfer at custodian or holder | 2.0% |
| Valuation error | token value diverges from appraisal | 2.0% |

## How a claim settles

1. The claimant must be an attested CEO in the KYC registry.
2. The contract checks the policy is active, the waiting period is over, and the loss exceeds the deductible.
3. Payout = (gross loss - deductible) x (1 - co-insurance), capped at limit - deductible.
4. Two of three officers approve on-chain.
5. A seven-day timelock allows disputes.
6. The junior tranche pays; the policy becomes Claimed.
7. A second approved claim on the same policy reverts.

## Proven on testnet

- 10 active contracts on Robinhood Chain, chainId 46630.
- 3 policies issued through the on-chain underwriting contract.
- 1 full claim cycle: $2M policy, $1.2M gross loss, $500k deductible, 10% co-insurance, **$630,000 paid**.
- Duplicate claim rejected by the contract.

## Status

Testnet MVP. Contracts are not audited. Not insurance in the legal sense. Not offered to retail.

## Contact

founder@your-domain.com