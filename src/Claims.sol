// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

import {PolicyNFT} from "./PolicyNFT.sol";
import {MeridianVault} from "./MeridianVault.sol";

/// @title Claims
/// @notice Заявка на выплату, подтверждения 2-из-3, таймлок, выплата из пула.
contract Claims is Ownable {
    enum Status {
        None,
        Submitted,
        Approved,
        Paid,
        Rejected
    }

    struct Claim {
        uint256 policyId;
        address claimant;
        uint256 amount;
        bytes32 evidenceHash;
        uint64 submittedAt;
        uint64 approvedAt;
        uint8 approvals;
        Status status;
    }

    PolicyNFT public immutable policyNFT;
    MeridianVault public immutable payoutVault;

    uint256 public threshold = 2;
    uint256 public timelock = 7 days;
    uint256 public nextClaimId = 1;

    mapping(address => bool) public isOfficer;
    mapping(uint256 => Claim) public claims;
    mapping(uint256 => mapping(address => bool)) public approvedBy;

    event OfficerUpdated(address indexed officer, bool allowed);
    event ClaimSubmitted(uint256 indexed claimId, uint256 indexed policyId, address indexed claimant, uint256 amount);
    event ClaimApproved(uint256 indexed claimId, address indexed officer, uint8 approvals);
    event ClaimExecuted(uint256 indexed claimId, address indexed claimant, uint256 amount);
    event ClaimRejected(uint256 indexed claimId);

    modifier onlyOfficer() {
        require(isOfficer[msg.sender], "Claims: not officer");
        _;
    }

    constructor(PolicyNFT policyNFT_, MeridianVault payoutVault_) Ownable(msg.sender) {
        policyNFT = policyNFT_;
        payoutVault = payoutVault_;
    }

    function setOfficer(address officer, bool allowed) external onlyOwner {
        isOfficer[officer] = allowed;
        emit OfficerUpdated(officer, allowed);
    }

    function setThreshold(uint256 threshold_) external onlyOwner {
        require(threshold_ >= 2 && threshold_ <= 5, "Claims: threshold");
        threshold = threshold_;
    }

    function setTimelock(uint256 timelock_) external onlyOwner {
        require(timelock_ >= 1 days && timelock_ <= 30 days, "Claims: timelock");
        timelock = timelock_;
    }

    function submit(uint256 policyId, uint256 amount, bytes32 evidenceHash) external returns (uint256 claimId) {
        require(policyNFT.ownerOf(policyId) == msg.sender, "Claims: not policy holder");
        PolicyNFT.Policy memory p = policyNFT.policy(policyId);
        require(p.status == PolicyNFT.Status.Active, "Claims: policy not active");
        require(amount > 0 && amount <= p.limit, "Claims: amount");
        require(evidenceHash != bytes32(0), "Claims: evidence");

        claimId = nextClaimId++;
        claims[claimId] = Claim({
            policyId: policyId,
            claimant: msg.sender,
            amount: amount,
            evidenceHash: evidenceHash,
            submittedAt: uint64(block.timestamp),
            approvedAt: 0,
            approvals: 0,
            status: Status.Submitted
        });

        emit ClaimSubmitted(claimId, policyId, msg.sender, amount);
    }

    function approve(uint256 claimId) external onlyOfficer {
        Claim storage c = claims[claimId];
        require(c.status == Status.Submitted, "Claims: status");
        require(!approvedBy[claimId][msg.sender], "Claims: double approve");

        approvedBy[claimId][msg.sender] = true;
        c.approvals += 1;

        if (c.approvals >= threshold) {
            c.status = Status.Approved;
            c.approvedAt = uint64(block.timestamp);
        }
        emit ClaimApproved(claimId, msg.sender, c.approvals);
    }

    function reject(uint256 claimId) external onlyOfficer {
        Claim storage c = claims[claimId];
        require(c.status == Status.Submitted, "Claims: status");
        c.status = Status.Rejected;
        emit ClaimRejected(claimId);
    }

    function execute(uint256 claimId) external {
        Claim storage c = claims[claimId];
        require(c.status == Status.Approved, "Claims: not approved");
        require(block.timestamp >= uint256(c.approvedAt) + timelock, "Claims: timelock");

        // checks-effects-interactions: статус меняем до перевода
        c.status = Status.Paid;
        policyNFT.setStatus(c.policyId, PolicyNFT.Status.Claimed);
        payoutVault.payClaim(c.claimant, c.amount);

        emit ClaimExecuted(claimId, c.claimant, c.amount);
    }
}
