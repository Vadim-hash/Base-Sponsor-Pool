# Nexus Sponsor Pool

A decentralized gas sponsorship and paymaster rebate pool deployed on the Base L2 network. Nexus enables Web3 protocols and dApp developers to fund gasless onboarding campaigns, allowing approved relayers to automatically reimburse end-user transaction fees within strict budget caps.

## Core Mechanics
* **Capped Rebate Execution:** Sponsors define a strict `maxRebateWei` per transaction, preventing compromised relayers or spam attacks from draining a campaign's liquidity in a single call.
* **Sovereign Budget Control:** Sponsors can cancel active campaigns at any time via `cancelSponsorCampaign`, instantly reclaiming 100% of their unspent ETH budget.
* **Automated Fee Routing:** A transparent 2.0% basis-point fee is deducted upon campaign creation and routed to the protocol treasury without interfering with active user rebate balances.

## Architecture & Security
Compiled with Solidity `0.8.37`. The contract strictly isolates campaign budgets from platform fees and enforces the Checks-Effects-Interactions pattern across `executeSponsoredRebate` and `cancelSponsorCampaign` to eliminate reentrancy vulnerabilities.
