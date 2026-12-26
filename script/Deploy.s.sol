// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Script, console2} from "forge-std/Script.sol";
import {VulnerableVault} from "../src/vulnerable/Reentrancy.sol";
import {VulnerableToken} from "../src/vulnerable/AccessControl.sol";
import {VulnerableWallet} from "../src/vulnerable/TxOrigin.sol";
import {VulnerableMultisig} from "../src/vulnerable/SignatureReplay.sol";
import {VulnerableBounty} from "../src/vulnerable/FrontRunning.sol";
import {VulnerableAuction} from "../src/vulnerable/DenialOfService.sol";
import {SecureVault} from "../src/secure/SecureVault.sol";
import {SecureToken} from "../src/secure/SecureToken.sol";
import {SecureWallet} from "../src/secure/SecureWallet.sol";
import {SecureMultisig} from "../src/secure/SecureMultisig.sol";
import {SecureBounty} from "../src/secure/SecureBounty.sol";
import {SecureAuction} from "../src/secure/SecureAuction.sol";

/// Deploie les douze contrats sur Anvil. Refuse toute autre chaine que la chaine locale 31337.
contract Deploy is Script {
    error LocalChainOnly();

    function run() external {
        if (block.chainid != 31337) revert LocalChainOnly();
        address deployer = msg.sender;
        address[] memory signers = new address[](3);
        signers[0] = makeAddr("signer1");
        signers[1] = makeAddr("signer2");
        signers[2] = makeAddr("signer3");
        bytes32 target = keccak256("satoshi");

        vm.startBroadcast();
        console2.log("VulnerableVault   ", address(new VulnerableVault()));
        console2.log("SecureVault       ", address(new SecureVault()));
        console2.log("VulnerableToken   ", address(new VulnerableToken(deployer)));
        console2.log("SecureToken       ", address(new SecureToken(deployer, deployer, deployer, deployer)));
        console2.log("VulnerableWallet  ", address(new VulnerableWallet{value: 1 ether}()));
        console2.log("SecureWallet      ", address(new SecureWallet{value: 1 ether}(deployer)));
        console2.log("VulnerableMultisig", address(new VulnerableMultisig{value: 1 ether}(signers, 2)));
        console2.log("SecureMultisig    ", address(new SecureMultisig{value: 1 ether}(signers, 2)));
        console2.log("VulnerableBounty  ", address(new VulnerableBounty{value: 1 ether}(target)));
        console2.log("SecureBounty      ", address(new SecureBounty{value: 1 ether}(target)));
        console2.log("VulnerableAuction ", address(new VulnerableAuction()));
        console2.log("SecureAuction     ", address(new SecureAuction(deployer, 1 days)));
        vm.stopBroadcast();
    }
}
