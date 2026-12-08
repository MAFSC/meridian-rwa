// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

import {PolicyNFT} from "./PolicyNFT.sol";
import {IPricingEngine} from "./interfaces/IPricingEngine.sol";
import {PremiumMath} from "./PremiumMath.sol";

/// @title Underwriting
/// @notice Продукты, скоринг, цена и выпуск полиса.
/// @dev Если Stylus-движок подключён — считает он, иначе локальный PremiumMath.
contract Underwriting is Ownable {
    using SafeERC20 for IERC20;

    struct Product {
        uint256 baseRateBps;
        uint256 minLimit;
        uint256 maxLimit;
        bool active;
    }

    IERC20 public immutable premiumToken;
    PolicyNFT public immutable policyNFT;
    IPricingEngine public pricingEngine;

    uint256 public minPremium = 25_000e6;
    uint256 public quoteCount;

    mapping(uint8 => Product) public products;

    event ProductUpdated(uint8 indexed productId, uint256 baseRateBps, uint256 minLimit, uint256 maxLimit, bool active);
    event PricingEngineUpdated(address indexed engine);
    event MinPremiumUpdated(uint256 minPremium);
    event PolicyIssued(
        uint256 indexed policyId,
        address indexed holder,
        uint8 indexed productId,
        uint256 limit,
        uint256 premium
    );

    constructor(IERC20 premiumToken_, PolicyNFT policyNFT_) Ownable(msg.sender) {
        premiumToken = premiumToken_;
        policyNFT = policyNFT_;
    }

    function setProduct(
        uint8 productId,
        uint256 baseRateBps,
        uint256 minLimit,
        uint256 maxLimit,
        bool active
    ) external onlyOwner {
        require(baseRateBps > 0 && baseRateBps <= 10_000, "Underwriting: rate");
        require(minLimit < maxLimit, "Underwriting: limits");
        products[productId] = Product({
            baseRateBps: baseRateBps,
            minLimit: minLimit,
            maxLimit: maxLimit,
            active: active
        });
        emit ProductUpdated(productId, baseRateBps, minLimit, maxLimit, active);
    }

    function setPricingEngine(address engine) external onlyOwner {
        pricingEngine = IPricingEngine(engine);
        emit PricingEngineUpdated(engine);
    }

    function setMinPremium(uint256 minPremium_) external onlyOwner {
        minPremium = minPremium_;
        emit MinPremiumUpdated(minPremium_);
    }

    /// @notice tier: 1 = A (×0.75), 2 = B (×1.0), 3 = C (×1.3)
    function scoreMultiplier(uint8 tier) public pure returns (uint256) {
        if (tier == 1) return 7_500;
        if (tier == 2) return 10_000;
        if (tier == 3) return 13_000;
        revert("Underwriting: tier");
    }

    function quote(
        uint8 productId,
        uint256 limit,
        uint8 tier,
        uint16 deductibleBps,
        uint256 termMonths
    ) public view returns (uint256) {
        Product memory p = products[productId];
        require(p.active, "Underwriting: product");
        require(limit >= p.minLimit && limit <= p.maxLimit, "Underwriting: limit");
        require(termMonths > 0 && termMonths <= 24, "Underwriting: term");

        uint256 scoreMult = scoreMultiplier(tier);
        uint256 dedMult = PremiumMath.deductibleMultiplier(deductibleBps);

        if (address(pricingEngine) != address(0)) {
            return
                pricingEngine.quote(limit, p.baseRateBps, scoreMult, dedMult, termMonths, minPremium);
        }
        return PremiumMath.quote(limit, p.baseRateBps, scoreMult, dedMult, termMonths, minPremium);
    }

    function issue(
        uint8 productId,
        uint256 limit,
        uint8 tier,
        uint16 deductibleBps,
        uint256 termMonths,
        bytes32 termsHash
    ) external returns (uint256 policyId) {
        uint256 premium = quote(productId, limit, tier, deductibleBps, termMonths);

        premiumToken.safeTransferFrom(msg.sender, address(this), premium);

        uint64 start = uint64(block.timestamp);
        uint64 end = uint64(block.timestamp + termMonths * 30 days);

        policyId = policyNFT.mint(
            msg.sender,
            PolicyNFT.Policy({
                productId: productId,
                limit: limit,
                premium: premium,
                deductibleBps: deductibleBps,
                start: start,
                end: end,
                termsHash: termsHash,
                status: PolicyNFT.Status.Active
            })
        );

        quoteCount += 1;
        emit PolicyIssued(policyId, msg.sender, productId, limit, premium);
    }
}
