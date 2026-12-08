// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice Stylus-движок цены. Живёт в WASM, вызывается как обычный контракт.
interface IPricingEngine {
    function quote(
        uint256 limit,
        uint256 baseRateBps,
        uint256 scoreMultBps,
        uint256 dedMultBps,
        uint256 termMonths,
        uint256 minPremium
    ) external view returns (uint256);
}
