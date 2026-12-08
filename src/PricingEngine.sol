// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {PremiumMath} from "./PremiumMath.sol";

/// @notice Solidity-двойник Stylus-движка: тот же интерфейс и формула.
contract PricingEngine {
    uint256 public engineVersion = 1;

    function quote(
        uint256 limit,
        uint256 baseRateBps,
        uint256 scoreMultBps,
        uint256 dedMultBps,
        uint256 termMonths,
        uint256 minPremium
    ) external pure returns (uint256) {
        return PremiumMath.quote(limit, baseRateBps, scoreMultBps, dedMultBps, termMonths, minPremium);
    }

    function setVersion(uint256 version) external {
        engineVersion = version;
    }
}
