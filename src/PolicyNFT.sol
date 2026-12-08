// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title PolicyNFT
/// @notice Полис как ERC-721: продукт, лимит, премия, франшиза, срок, хеш условий.
contract PolicyNFT is ERC721, Ownable {
    enum Status {
        Active,
        Claimed,
        Expired,
        Cancelled
    }

    struct Policy {
        uint8 productId;
        uint256 limit;
        uint256 premium;
        uint16 deductibleBps;
        uint64 start;
        uint64 end;
        bytes32 termsHash;
        Status status;
    }

    uint256 public nextPolicyId = 1;

    mapping(address => bool) public isManager;
    mapping(uint256 => Policy) private _policies;

    string private _baseTokenURI;

    event PolicyMinted(uint256 indexed policyId, address indexed holder, uint8 productId, uint256 limit);
    event PolicyStatusChanged(uint256 indexed policyId, Status status);
    event ManagerUpdated(address indexed manager, bool allowed);

    modifier onlyManager() {
        require(isManager[msg.sender], "PolicyNFT: not manager");
        _;
    }

    constructor() ERC721("MERIDIAN RWA Policy", "MRWP") Ownable(msg.sender) {}

    function setManager(address manager, bool allowed) external onlyOwner {
        isManager[manager] = allowed;
        emit ManagerUpdated(manager, allowed);
    }

    function setBaseURI(string calldata uri) external onlyOwner {
        _baseTokenURI = uri;
    }

    function mint(address to, Policy calldata p) external onlyManager returns (uint256 policyId) {
        policyId = nextPolicyId++;
        _policies[policyId] = p;
        _safeMint(to, policyId);
        emit PolicyMinted(policyId, to, p.productId, p.limit);
    }

    function setStatus(uint256 policyId, Status status) external onlyManager {
        require(_ownerOf(policyId) != address(0), "PolicyNFT: unknown policy");
        _policies[policyId].status = status;
        emit PolicyStatusChanged(policyId, status);
    }

    function policy(uint256 policyId) external view returns (Policy memory) {
        return _policies[policyId];
    }

    function _baseURI() internal view override returns (string memory) {
        return _baseTokenURI;
    }
}
