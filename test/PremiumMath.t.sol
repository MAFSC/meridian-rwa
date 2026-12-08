// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {PremiumMath} from "../src/PremiumMath.sol";

contract PremiumMathTest is Test {
    function test_CustodyQuote() public pure {
        // $10M, 2%, tier B, франшиза 15%, 12 месяцев → $140k
        uint256 premium = PremiumMath.quote(10_000_000e6, 200, 10_000, 7_000, 12, 25_000e6);
        assertEq(premium, 140_000e6);
    }

    function test_MinPremiumApplies() public pure {
        uint256 premium = PremiumMath.quote(100_000e6, 200, 10_000, 10_000, 1, 25_000e6);
        assertEq(premium, 25_000e6);
    }

    function test_DeductibleMultiplier() public pure {
        assertEq(PremiumMath.deductibleMultiplier(500), 10_000);
        assertEq(PremiumMath.deductibleMultiplier(1_000), 8_000);
        assertEq(PremiumMath.deductibleMultiplier(1_500), 7_000);
        assertEq(PremiumMath.deductibleMultiplier(2_000), 6_000);
        assertEq(PremiumMath.deductibleMultiplier(2_500), 5_000);
    }

    function test_HalfTerm() public pure {
        uint256 full = PremiumMath.quote(10_000_000e6, 200, 10_000, 7_000, 12, 25_000e6);
        uint256 half = PremiumMath.quote(10_000_000e6, 200, 10_000, 7_000, 6, 25_000e6);
        assertEq(half * 2, full);
    }
}
