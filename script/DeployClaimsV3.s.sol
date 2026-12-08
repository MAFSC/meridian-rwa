// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {ClaimsV3} from "../src/ClaimsV3.sol";
import {IKYC} from "../src/interfaces/IKYC.sol";
import {PolicyNFT} from "../src/PolicyNFT.sol";
import {MeridianVault} from "../src/MeridianVault.sol";

contract DeployClaimsV3 is Script {
    address constant POLICY = 0xA3396F1B4accCde7f148963A741d87527899BaD3;
    address constant JUNIOR = 0x8785F70c494713898D0a6212Fd5dad8377920520;
    address constant KYC = 0xBe9861a0EEA1A414F7deFc51c978C49552Bd6AeA;

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(pk);

        vm.startBroadcast(pk);

        ClaimsV3 claims = new ClaimsV3(PolicyNFT(POLICY), MeridianVault(JUNIOR), IKYC(KYC));

        claims.setTerms(1, 500, 30 days);
        claims.setTerms(2, 500, 30 days);
        claims.setTerms(3, 1_000, 30 days);
        claims.setTerms(4, 500, 30 days);
        claims.setTerms(5, 1_000, 30 days);
        claims.setTerms(6, 1_500, 90 days);

        claims.setOfficer(deployer, true);
        claims.setThreshold(2);
        claims.setTimelock(7 days);

        PolicyNFT(POLICY).setManager(address(claims), true);
        MeridianVault(JUNIOR).setController(address(claims));

        vm.stopBroadcast();

        console2.log("ClaimsV3", address(claims));
    }
}
