// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title ValuationOracle
/// @notice Оценка RWA-актива из двух независимых источников.
/// @dev Финализируется, когда два аттестера дали значения в пределах допуска.
///      Для дома это оценщики, для акций — NAV/оракул цены.
contract ValuationOracle is Ownable {
    struct Attestation {
        uint256 value;
        uint64 timestamp;
    }

    struct Valuation {
        uint256 value;
        uint64 updatedAt;
    }

    uint256 public toleranceBps = 1_000; // 10%
    uint256 public maxAge = 1 days;

    mapping(address => bool) public isAttester;
    mapping(bytes32 => address[]) private _attesters;
    mapping(bytes32 => mapping(address => Attestation)) private _latest;
    mapping(bytes32 => Valuation) public valuations;

    event AttesterUpdated(address indexed attester, bool allowed);
    event Attested(bytes32 indexed assetId, address indexed attester, uint256 value);
    event Finalized(bytes32 indexed assetId, uint256 value, uint64 updatedAt);

    constructor() Ownable(msg.sender) {}

    function setAttester(address attester, bool allowed) external onlyOwner {
        isAttester[attester] = allowed;
        emit AttesterUpdated(attester, allowed);
    }

    function setTolerance(uint256 bps) external onlyOwner {
        require(bps <= 5_000, "Oracle: tolerance too high");
        toleranceBps = bps;
    }

    function setMaxAge(uint256 seconds_) external onlyOwner {
        maxAge = seconds_;
    }

    function attestersOf(bytes32 assetId) external view returns (address[] memory) {
        return _attesters[assetId];
    }

    function attest(bytes32 assetId, uint256 value) external {
        require(isAttester[msg.sender], "Oracle: not attester");
        require(value > 0, "Oracle: zero value");

        if (_latest[assetId][msg.sender].timestamp == 0) {
            _attesters[assetId].push(msg.sender);
        }
        _latest[assetId][msg.sender] = Attestation({value: value, timestamp: uint64(block.timestamp)});
        emit Attested(assetId, msg.sender, value);
        _tryFinalize(assetId, value);
    }

    function isFresh(bytes32 assetId) public view returns (bool) {
        uint64 updatedAt = valuations[assetId].updatedAt;
        return updatedAt != 0 && block.timestamp <= uint256(updatedAt) + maxAge;
    }

    function _tryFinalize(bytes32 assetId, uint256 value) private {
        address[] storage list = _attesters[assetId];
        for (uint256 i = 0; i < list.length; i++) {
            address other = list[i];
            if (other == msg.sender) continue;

            Attestation memory a = _latest[assetId][other];
            if (a.timestamp == 0 || block.timestamp > uint256(a.timestamp) + maxAge) continue;

            uint256 lower = value < a.value ? value : a.value;
            uint256 diff = value > a.value ? value - a.value : a.value - value;
            if (diff * 10_000 <= lower * toleranceBps) {
                valuations[assetId] = Valuation({value: lower, updatedAt: uint64(block.timestamp)});
                emit Finalized(assetId, lower, uint64(block.timestamp));
                return;
            }
        }
    }
}
