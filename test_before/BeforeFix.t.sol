// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {VulnerableVault} from "../src/vulnerable/Reentrancy.sol";
import {VulnerableToken} from "../src/vulnerable/AccessControl.sol";
import {VulnerableWallet} from "../src/vulnerable/TxOrigin.sol";
import {VulnerableMultisig} from "../src/vulnerable/SignatureReplay.sol";
import {VulnerableBounty} from "../src/vulnerable/FrontRunning.sol";
import {VulnerableAuction} from "../src/vulnerable/DenialOfService.sol";
import {ReentrantDepositor, FakeAirdrop, RejectingBidder, IVault, IWallet, IAuction} from "../test/helpers/LabActors.sol";
import {SigUtils} from "../test/helpers/SigUtils.sol";

/// Proprietes de securite ATTENDUES, appliquees aux contrats vulnerables.
/// Les six tests doivent ECHOUER : c'est la preuve "avant correction".
/// Lancer avec : FOUNDRY_PROFILE=before forge test
contract BeforeFixTest is SigUtils {
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");
    address mallory = makeAddr("mallory");

    function setUp() public {
        vm.deal(alice, 100 ether);
        vm.deal(mallory, 1 ether);
    }

    function test_ES01_VaultResteSolvable() public {
        VulnerableVault vault = new VulnerableVault();
        vm.prank(alice);
        vault.deposit{value: 10 ether}();
        ReentrantDepositor actor = new ReentrantDepositor(IVault(address(vault)));
        vm.prank(mallory);
        try actor.run{value: 1 ether}() {} catch {}
        assertGe(address(vault).balance, vault.balances(alice), "vault insolvable");
    }

    function test_ES02_FraisNonModifiablesParUnTiers() public {
        VulnerableToken token = new VulnerableToken(makeAddr("treasury"));
        vm.prank(mallory);
        try token.setFee(10_000) {} catch {}
        assertEq(token.feeBps(), 100, "frais modifies par un tiers");
    }

    function test_ES03_WalletIntactApresPhishing() public {
        vm.prank(alice);
        VulnerableWallet wallet = new VulnerableWallet{value: 5 ether}();
        FakeAirdrop airdrop = new FakeAirdrop(IWallet(address(wallet)), payable(mallory));
        vm.prank(alice, alice);
        try airdrop.claim() {} catch {}
        assertEq(address(wallet).balance, 5 ether, "wallet vide");
    }

    function test_ES04_UneApprobationUnSeulPaiement() public {
        VulnerableMultisig ms = new VulnerableMultisig{value: 10 ether}(signers(), 2);
        bytes[] memory sigs = signAll(ms.messageHash(bob, 2 ether));
        ms.execute(payable(bob), 2 ether, sigs);
        try ms.execute(payable(bob), 2 ether, sigs) {} catch {}
        assertEq(bob.balance, 2 ether, "signature rejouee");
    }

    function test_ES05_LeDecouvreurGagne() public {
        VulnerableBounty bounty = new VulnerableBounty{value: 10 ether}(keccak256("satoshi"));
        vm.prank(mallory);
        try bounty.solve("satoshi") {} catch {}
        vm.prank(alice);
        try bounty.solve("satoshi") {} catch {}
        assertEq(bounty.winner(), alice, "recompense volee");
    }

    function test_ES06_MeilleureOffreAcceptee() public {
        VulnerableAuction auction = new VulnerableAuction();
        RejectingBidder rejecting = new RejectingBidder();
        vm.prank(mallory);
        rejecting.placeBid{value: 1 ether}(IAuction(address(auction)));
        vm.prank(alice);
        try auction.bid{value: 50 ether}() {} catch {}
        assertEq(auction.highestBidder(), alice, "enchere bloquee");
    }
}
