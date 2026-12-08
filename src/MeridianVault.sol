// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC4626} from "@openzeppelin/contracts/token/ERC20/extensions/ERC4626.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title MeridianVault
/// @notice Один транш пула: ERC-4626 + cap, lockup и выплата клеймов контроллером.
/// @dev trancheId: 0 — senior, 1 — mezz, 2 — junior.
contract MeridianVault is ERC4626, Ownable {
    using SafeERC20 for IERC20;

    uint8 public immutable trancheId;
    uint256 public cap;
    uint256 public lockup;
    address public controller;

    mapping(address => uint256) public lastDepositAt;

    event CapUpdated(uint256 cap);
    event LockupUpdated(uint256 lockup);
    event ControllerUpdated(address controller);
    event ClaimPaid(address indexed to, uint256 amount);

    constructor(IERC20 asset_, string memory name_, string memory symbol_, uint8 trancheId_)
        ERC4626(asset_)
        ERC20(name_, symbol_)
        Ownable(msg.sender)
    {
        trancheId = trancheId_;
    }

    function setCap(uint256 cap_) external onlyOwner {
        cap = cap_;
        emit CapUpdated(cap_);
    }

    function setLockup(uint256 lockup_) external onlyOwner {
        lockup = lockup_;
        emit LockupUpdated(lockup_);
    }

    function setController(address controller_) external onlyOwner {
        controller = controller_;
        emit ControllerUpdated(controller_);
    }

    /// @inheritdoc ERC4626
    function maxDeposit(address) public view override returns (uint256) {
        uint256 assets = totalAssets();
        if (assets >= cap) return 0;
        return cap - assets;
    }

    function _deposit(address caller, address receiver, uint256 assets, uint256 shares) internal override {
        require(totalAssets() + assets <= cap, "MeridianVault: cap");
        lastDepositAt[receiver] = block.timestamp;
        super._deposit(caller, receiver, assets, shares);
    }

    function _withdraw(
        address caller,
        address receiver,
        address owner,
        uint256 assets,
        uint256 shares
    ) internal override {
        require(block.timestamp >= lastDepositAt[owner] + lockup, "MeridianVault: lockup");
        super._withdraw(caller, receiver, owner, assets, shares);
    }

    /// @notice Выплата по одобренному клейму. Уменьшает NAV, доли не сжигаются.
    function payClaim(address to, uint256 amount) external {
        require(msg.sender == controller, "MeridianVault: only controller");
        IERC20(asset()).safeTransfer(to, amount);
        emit ClaimPaid(to, amount);
    }
}
