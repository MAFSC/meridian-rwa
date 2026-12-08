// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IKYC {
    function isVerified(address subject) external view returns (bool);
    function roleOf(address subject) external view returns (bytes32);
}
