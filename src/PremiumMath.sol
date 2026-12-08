// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice Резервная формула цены. Используется, если Stylus-движок не подключён.
/// @dev Все ставки и множители — в базисных пунктах (10 000 = 1.0).
library PremiumMath {
    uint256 internal constant BPS = 10_000;

    /// @param limit лимит покрытия в единицах стейблкоина (6 decimals)
    /// @param baseRateBps базовая ставка продукта, например 200 = 2%
    /// @param scoreMultBps множитель tier: 7 500 / 10 000 / 13 000
    /// @param dedMultBps множитель франшизы: 10 000 / 8 000 / 7 000 / 6 000 / 5 000
    /// @param termMonths срок в месяцах
    /// @param minPremium минимальная премия
    function quote(
        uint256 limit,
        uint256 baseRateBps,
        uint256 scoreMultBps,
        uint256 dedMultBps,
        uint256 termMonths,
        uint256 minPremium
    ) internal pure returns (uint256) {
        uint256 numerator = limit * baseRateBps * scoreMultBps * dedMultBps * termMonths;
        uint256 denominator = BPS * BPS * BPS * 12;
        uint256 premium = numerator / denominator;
        return premium < minPremium ? minPremium : premium;
    }

    /// @notice Франшиза 5% → 1.0; 10% → 0.8; 15% → 0.7; 20% → 0.6; 25%+ → 0.5
    function deductibleMultiplier(uint256 deductibleBps) internal pure returns (uint256) {
        if (deductibleBps <= 500) return 10_000;
        if (deductibleBps <= 1_000) return 8_000;
        if (deductibleBps <= 1_500) return 7_000;
        if (deductibleBps <= 2_000) return 6_000;
        return 5_000;
    }
}
