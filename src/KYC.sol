// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract KYC is Ownable {
    struct Record { bool verified; uint8 level; uint64 expiry; bytes32 role; }

    mapping(address => Record) public records;
    mapping(address => bool) public isVerifier;

    event VerifierUpdated(address indexed verifier, bool allowed);
    event Verified(address indexed subject, bytes32 role, uint8 level, uint64 expiry);
    event Revoked(address indexed subject);

    modifier onlyVerifier() {
        require(isVerifier[msg.sender] || msg.sender == owner(), "KYC: not verifier");
        _;
    }

    constructor() Ownable(msg.sender) {}

    function setVerifier(address verifier, bool allowed) external onlyOwner {
        isVerifier[verifier] = allowed;
        emit VerifierUpdated(verifier, allowed);
    }

    function verify(address subject, bytes32 role, uint8 level, uint64 expiry) external onlyVerifier {
        require(subject != address(0), "KYC: zero address");
        require(expiry > block.timestamp, "KYC: expiry");
        records[subject] = Record({verified: true, level: level, expiry: expiry, role: role});
        emit Verified(subject, role, level, expiry);
    }

    function revoke(address subject) external onlyVerifier {
        records[subject].verified = false;
        emit Revoked(subject);
    }

    function isVerified(address subject) public view returns (bool) {
        Record memory r = records[subject];
        return r.verified && r.expiry > block.timestamp;
    }

    function roleOf(address subject) external view returns (bytes32) {
        return records[subject].role;
    }
}
