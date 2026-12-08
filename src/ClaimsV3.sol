// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {PolicyNFT} from "./PolicyNFT.sol";
import {MeridianVault} from "./MeridianVault.sol";
import {IKYC} from "./interfaces/IKYC.sol";

contract ClaimsV3 is Ownable {
    enum Status { None, Submitted, Approved, Paid, Rejected }

    struct Terms { uint16 coInsuranceBps; uint32 waitingPeriod; }

    struct Claim {
        uint256 policyId;
        address claimant;
        uint256 grossLoss;
        uint256 deductible;
        uint256 payout;
        bytes32 evidenceHash;
        uint64 submittedAt;
        uint64 approvedAt;
        uint8 approvals;
        Status status;
    }

    uint256 public constant BPS = 10_000;
    bytes32 public constant CEO_ROLE = bytes32("CEO");

    PolicyNFT public immutable policyNFT;
    MeridianVault public immutable payoutVault;
    IKYC public immutable kyc;

    uint256 public threshold = 2;
    uint256 public timelock = 7 days;
    uint256 public nextClaimId = 1;

    mapping(uint8 => Terms) public terms;
    mapping(address => bool) public isOfficer;
    mapping(uint256 => Claim) public claims;
    mapping(uint256 => mapping(address => bool)) public approvedBy;

    event TermsUpdated(uint8 indexed productId, uint16 coInsuranceBps, uint32 waitingPeriod);
    event OfficerUpdated(address indexed officer, bool allowed);
    event ClaimSubmitted(uint256 indexed claimId, uint256 indexed policyId, address indexed claimant,
        uint256 grossLoss, uint256 deductible, uint256 payout);
    event ClaimApproved(uint256 indexed claimId, address indexed officer, uint8 approvals);
    event ClaimExecuted(uint256 indexed claimId, address indexed claimant, uint256 payout);
    event ClaimRejected(uint256 indexed claimId);

    modifier onlyOfficer() {
        require(isOfficer[msg.sender], "ClaimsV3: not officer");
        _;
    }

    constructor(PolicyNFT policyNFT_, MeridianVault payoutVault_, IKYC kyc_) Ownable(msg.sender) {
        require(address(kyc_) != address(0), "ClaimsV3: kyc");
        policyNFT = policyNFT_;
        payoutVault = payoutVault_;
        kyc = kyc_;
    }

    function setTerms(uint8 productId, uint16 coInsuranceBps, uint32 waitingPeriod) external onlyOwner {
        require(coInsuranceBps <= 5_000, "ClaimsV3: co-insurance");
        require(waitingPeriod <= 180 days, "ClaimsV3: waiting");
        terms[productId] = Terms(coInsuranceBps, waitingPeriod);
        emit TermsUpdated(productId, coInsuranceBps, waitingPeriod);
    }

    function setOfficer(address officer, bool allowed) external onlyOwner {
        isOfficer[officer] = allowed;
        emit OfficerUpdated(officer, allowed);
    }

    function setThreshold(uint256 t) external onlyOwner {
        require(t >= 2 && t <= 5, "ClaimsV3: threshold");
        threshold = t;
    }

    function setTimelock(uint256 t) external onlyOwner {
        require(t >= 1 days && t <= 30 days, "ClaimsV3: timelock");
        timelock = t;
    }

    function submit(uint256 policyId, uint256 grossLoss, bytes32 evidenceHash)
        external returns (uint256 claimId)
    {
        require(kyc.isVerified(msg.sender), "ClaimsV3: KYC required");
        require(kyc.roleOf(msg.sender) == CEO_ROLE, "ClaimsV3: CEO only");
        require(policyNFT.ownerOf(policyId) == msg.sender, "ClaimsV3: not holder");

        PolicyNFT.Policy memory p = policyNFT.policy(policyId);
        require(p.status == PolicyNFT.Status.Active, "ClaimsV3: policy not active");
        require(block.timestamp >= uint256(p.start) + terms[p.productId].waitingPeriod, "ClaimsV3: waiting period");
        require(grossLoss > 0 && evidenceHash != bytes32(0), "ClaimsV3: input");

        uint256 deductible = (p.limit * uint256(p.deductibleBps)) / BPS;
        require(grossLoss > deductible, "ClaimsV3: below deductible");

        uint256 payout = ((grossLoss - deductible) * (BPS - terms[p.productId].coInsuranceBps)) / BPS;
        uint256 maxPayout = p.limit - deductible;
        if (payout > maxPayout) payout = maxPayout;
        require(payout > 0, "ClaimsV3: zero payout");

        claimId = nextClaimId++;
        claims[claimId] = Claim({
            policyId: policyId,
            claimant: msg.sender,
            grossLoss: grossLoss,
            deductible: deductible,
            payout: payout,
            evidenceHash: evidenceHash,
            submittedAt: uint64(block.timestamp),
            approvedAt: 0,
            approvals: 0,
            status: Status.Submitted
        });

        emit ClaimSubmitted(claimId, policyId, msg.sender, grossLoss, deductible, payout);
    }

    function approve(uint256 claimId) external onlyOfficer {
        Claim storage c = claims[claimId];
        require(c.status == Status.Submitted, "ClaimsV3: status");
        require(!approvedBy[claimId][msg.sender], "ClaimsV3: double approve");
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
        require(c.status == Status.Submitted, "ClaimsV3: status");
        c.status = Status.Rejected;
        emit ClaimRejected(claimId);
    }

    function execute(uint256 claimId) external {
        Claim storage c = claims[claimId];
        require(c.status == Status.Approved, "ClaimsV3: not approved");
        require(block.timestamp >= uint256(c.approvedAt) + timelock, "ClaimsV3: timelock");
        require(policyNFT.policy(c.policyId).status == PolicyNFT.Status.Active, "ClaimsV3: policy not active");

        c.status = Status.Paid;
        policyNFT.setStatus(c.policyId, PolicyNFT.Status.Claimed);
        payoutVault.payClaim(c.claimant, c.payout);
        emit ClaimExecuted(claimId, c.claimant, c.payout);
    }
}
