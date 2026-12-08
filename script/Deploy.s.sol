// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console2} from "forge-std/Script.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {MockUSDG} from "../src/MockUSDG.sol";
import {MeridianVault} from "../src/MeridianVault.sol";
import {PolicyNFT} from "../src/PolicyNFT.sol";
import {ValuationOracle} from "../src/ValuationOracle.sol";
import {Underwriting} from "../src/Underwriting.sol";
import {Claims} from "../src/Claims.sol";

/// @notice Полный деплой MERIDIAN RWA на Robinhood Chain testnet (chainId 46630).
/// @dev Запуск:
///      forge script script/Deploy.s.sol:Deploy --rpc-url $RH_RPC \
///        --private-key $PRIVATE_KEY --broadcast
contract Deploy is Script {
    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(pk);

        vm.startBroadcast(pk);

        MockUSDG usdg = new MockUSDG();

        MeridianVault senior = new MeridianVault(IERC20(address(usdg)), "MERIDIAN Senior", "mSEN", 0);
        MeridianVault mezz = new MeridianVault(IERC20(address(usdg)), "MERIDIAN Mezzanine", "mMEZ", 1);
        MeridianVault junior = new MeridianVault(IERC20(address(usdg)), "MERIDIAN Junior", "mJUN", 2);

        senior.setCap(25_000_000e6);
        senior.setLockup(90 days);
        mezz.setCap(9_000_000e6);
        mezz.setLockup(180 days);
        junior.setCap(6_000_000e6);
        junior.setLockup(365 days);

        PolicyNFT policyNFT = new PolicyNFT();
        ValuationOracle oracle = new ValuationOracle();
        Underwriting underwriting = new Underwriting(IERC20(address(usdg)), policyNFT);
        Claims claims = new Claims(policyNFT, junior);

        policyNFT.setManager(address(underwriting), true);
        policyNFT.setManager(address(claims), true);
        junior.setController(address(claims));

        // 1 юридический дефект, 2 отказ эмитента, 3 сбой контракта,
        // 4 кража ключей, 5 ошибка оценки
        underwriting.setProduct(1, 150, 1_000_000e6, 25_000_000e6, true);
        underwriting.setProduct(2, 300, 1_000_000e6, 20_000_000e6, true);
        underwriting.setProduct(3, 350, 1_000_000e6, 15_000_000e6, true);
        underwriting.setProduct(4, 200, 5_000_000e6, 50_000_000e6, true);
        underwriting.setProduct(5, 200, 1_000_000e6, 20_000_000e6, true);

        oracle.setAttester(deployer, true);
        claims.setOfficer(deployer, true);
        claims.setThreshold(2);
        claims.setTimelock(7 days);

        // тестовые деньги для сценария
        usdg.mint(deployer, 1_000_000e6);

        vm.stopBroadcast();

        console2.log("chainId", block.chainid);
        console2.log("deployer", deployer);
        console2.log("USDG", address(usdg));
        console2.log("Vault senior", address(senior));
        console2.log("Vault mezz", address(mezz));
        console2.log("Vault junior", address(junior));
        console2.log("PolicyNFT", address(policyNFT));
        console2.log("ValuationOracle", address(oracle));
        console2.log("Underwriting", address(underwriting));
        console2.log("Claims", address(claims));
    }
}
