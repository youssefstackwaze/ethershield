// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {SecureVault} from "../../src/secure/SecureVault.sol";
import {SecureToken} from "../../src/secure/SecureToken.sol";
import {SecureWallet} from "../../src/secure/SecureWallet.sol";
import {SecureMultisig} from "../../src/secure/SecureMultisig.sol";
import {SecureBounty} from "../../src/secure/SecureBounty.sol";
import {SecureAuction} from "../../src/secure/SecureAuction.sol";
import {ReentrantDepositor, FakeAirdrop, RejectingBidder, IVault, IWallet, IAuction} from "../helpers/LabActors.sol";
import {SigUtils} from "../helpers/SigUtils.sol";

/// Module M5 : les memes scenarios sur les contrats corriges, plus l'usage legitime.
contract RegressionTest is SigUtils {
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");
    address mallory = makeAddr("mallory");
    address treasury = makeAddr("treasury");
    address minter = makeAddr("minter");
    address config = makeAddr("config");

    function setUp() public {
        vm.deal(alice, 100 ether);
        vm.deal(bob, 100 ether);
        vm.deal(mallory, 1 ether);
    }

    // ---------- ES-01 ----------
    function test_ES01_ReentrancyBloquee() public {
        SecureVault vault = new SecureVault();
        vm.prank(alice);
        vault.deposit{value: 10 ether}();
        ReentrantDepositor actor = new ReentrantDepositor(IVault(address(vault)));

        vm.prank(mallory);
        vm.expectRevert(SecureVault.TransferFailed.selector);
        actor.run{value: 1 ether}();
        assertEq(address(vault).balance, 10 ether);
    }

    function test_ES01_RetraitLegitime() public {
        SecureVault vault = new SecureVault();
        vm.startPrank(alice);
        vault.deposit{value: 10 ether}();
        vault.withdrawAll();
        assertEq(alice.balance, 100 ether);
        vm.expectRevert(SecureVault.NoBalance.selector);
        vault.withdrawAll();
        vm.stopPrank();
    }

    // ---------- Constats Slither corriges ----------
    function test_Slither_AdresseZeroRejetee() public {
        vm.expectRevert(SecureAuction.ZeroAddress.selector);
        new SecureAuction(address(0), 1 days);

        SecureWallet wallet = new SecureWallet{value: 1 ether}(alice);
        vm.prank(alice);
        vm.expectRevert(SecureWallet.ZeroAddress.selector);
        wallet.transferTo(payable(address(0)), 1 ether);

        SecureMultisig ms = new SecureMultisig{value: 1 ether}(signers(), 2);
        bytes[] memory sigs = signAll(ms.transferDigest(address(0), 1 ether, 0, block.timestamp));
        vm.expectRevert(SecureMultisig.ZeroAddress.selector);
        ms.execute(payable(address(0)), 1 ether, block.timestamp, sigs);
    }

    // ---------- ES-02 ----------
    function _token() internal returns (SecureToken) {
        return new SecureToken(address(this), minter, config, treasury);
    }

    function test_ES02_AppelantSansRoleRejete() public {
        SecureToken token = _token();
        bytes32 configRole = token.CONFIG_ROLE();
        bytes32 minterRole = token.MINTER_ROLE();
        vm.startPrank(mallory);
        vm.expectRevert(_unauthorized(mallory, configRole));
        token.setTreasury(mallory);
        vm.expectRevert(_unauthorized(mallory, configRole));
        token.setFee(10_000);
        vm.expectRevert(_unauthorized(mallory, minterRole));
        token.mint(mallory, 1 ether);
        vm.stopPrank();
    }

    function test_ES02_SeparationDesRoles() public {
        SecureToken token = _token();
        bytes32 minterRole = token.MINTER_ROLE();
        vm.prank(config);
        vm.expectRevert(_unauthorized(config, minterRole));
        token.mint(config, 1 ether);
    }

    function test_ES02_BornesEtUsageLegitime() public {
        SecureToken token = _token();
        vm.startPrank(config);
        vm.expectRevert(SecureToken.FeeTooHigh.selector);
        token.setFee(501);
        token.setFee(200);
        vm.stopPrank();

        uint256 cap = token.MAX_SUPPLY();
        vm.startPrank(minter);
        token.mint(alice, 100 ether);
        vm.expectRevert(SecureToken.CapExceeded.selector);
        token.mint(alice, cap);
        vm.stopPrank();

        vm.prank(alice);
        assertTrue(token.transfer(bob, 100 ether));
        assertEq(token.balanceOf(bob), 98 ether);
        assertEq(token.balanceOf(treasury), 2 ether);
    }

    function _unauthorized(address who, bytes32 role) internal pure returns (bytes memory) {
        return abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, who, role);
    }

    // ---------- ES-03 ----------
    function test_ES03_PhishingTxOriginBloque() public {
        SecureWallet wallet = new SecureWallet{value: 5 ether}(alice);
        FakeAirdrop airdrop = new FakeAirdrop(IWallet(address(wallet)), payable(mallory));
        vm.prank(alice, alice);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, address(airdrop)));
        airdrop.claim();
        assertEq(address(wallet).balance, 5 ether);
    }

    function test_ES03_UsageLegitime() public {
        SecureWallet wallet = new SecureWallet{value: 5 ether}(alice);
        vm.prank(alice);
        wallet.transferTo(payable(bob), 2 ether);
        assertEq(bob.balance, 102 ether);
    }

    // ---------- ES-04 ----------
    function test_ES04_RejeuMemeContratBloque() public {
        SecureMultisig ms = new SecureMultisig{value: 10 ether}(signers(), 2);
        uint256 deadline = block.timestamp + 1 hours;
        bytes[] memory sigs = signAll(ms.transferDigest(bob, 2 ether, 0, deadline));
        ms.execute(payable(bob), 2 ether, deadline, sigs);
        assertEq(bob.balance, 102 ether);

        vm.expectRevert(SecureMultisig.InvalidSigner.selector);
        ms.execute(payable(bob), 2 ether, deadline, sigs);
        assertEq(address(ms).balance, 8 ether);
    }

    function test_ES04_RejeuAutreContratBloque() public {
        SecureMultisig a = new SecureMultisig{value: 2 ether}(signers(), 2);
        SecureMultisig b = new SecureMultisig{value: 2 ether}(signers(), 2);
        uint256 deadline = block.timestamp + 1 hours;
        bytes[] memory sigs = signAll(a.transferDigest(bob, 2 ether, 0, deadline));
        vm.expectRevert(SecureMultisig.InvalidSigner.selector);
        b.execute(payable(bob), 2 ether, deadline, sigs);
    }

    function test_ES04_RejeuAutreChaineBloque() public {
        SecureMultisig ms = new SecureMultisig{value: 2 ether}(signers(), 2);
        uint256 deadline = block.timestamp + 1 hours;
        bytes[] memory sigs = signAll(ms.transferDigest(bob, 2 ether, 0, deadline));
        vm.chainId(999);
        vm.expectRevert(SecureMultisig.InvalidSigner.selector);
        ms.execute(payable(bob), 2 ether, deadline, sigs);
    }

    function test_ES04_SignatureExpiree() public {
        SecureMultisig ms = new SecureMultisig{value: 2 ether}(signers(), 2);
        uint256 deadline = block.timestamp + 1 hours;
        bytes[] memory sigs = signAll(ms.transferDigest(bob, 2 ether, 0, deadline));
        vm.warp(deadline + 1);
        vm.expectRevert(SecureMultisig.Expired.selector);
        ms.execute(payable(bob), 2 ether, deadline, sigs);
    }

    function test_ES04_SignataireDupliqueRejete() public {
        SecureMultisig ms = new SecureMultisig{value: 2 ether}(signers(), 2);
        uint256 deadline = block.timestamp + 1 hours;
        bytes[] memory sigs = signAll(ms.transferDigest(bob, 2 ether, 0, deadline));
        sigs[1] = sigs[0];
        vm.expectRevert(SecureMultisig.InvalidSigner.selector);
        ms.execute(payable(bob), 2 ether, deadline, sigs);
    }

    // ---------- ES-05 ----------
    function test_ES05_CopieDeLaRevelationBloquee() public {
        SecureBounty bounty = new SecureBounty{value: 10 ether}(keccak256("satoshi"));
        bytes32 salt = keccak256("sel aleatoire d'Alice");
        bytes32 hash = bounty.commitmentOf(alice, "satoshi", salt);
        vm.prank(alice);
        bounty.commit(hash);
        // Mallory copie l'engagement d'Alice des qu'elle le voit
        vm.prank(mallory);
        bounty.commit(hash);
        vm.roll(block.number + bounty.REVEAL_DELAY());

        // puis copie la revelation, placee AVANT celle d'Alice
        vm.prank(mallory);
        vm.expectRevert(SecureBounty.BadReveal.selector);
        bounty.reveal("satoshi", salt);

        // un engagement cree maintenant arrive trop tard
        bytes32 late = bounty.commitmentOf(mallory, "satoshi", salt);
        vm.startPrank(mallory);
        bounty.commit(late);
        vm.expectRevert(SecureBounty.TooEarly.selector);
        bounty.reveal("satoshi", salt);
        vm.stopPrank();

        vm.prank(alice);
        bounty.reveal("satoshi", salt);
        assertEq(bounty.winner(), alice);
        assertEq(alice.balance, 110 ether);
    }

    // ---------- ES-06 ----------
    function test_ES06_EncherisseurRefusantEthNeBloquePas() public {
        SecureAuction auction = new SecureAuction(treasury, 1 days);
        RejectingBidder rejecting = new RejectingBidder();
        vm.prank(mallory);
        rejecting.placeBid{value: 1 ether}(IAuction(address(auction)));

        vm.prank(alice);
        auction.bid{value: 50 ether}();
        assertEq(auction.highestBidder(), alice);
        assertEq(auction.pendingReturns(address(rejecting)), 1 ether);
    }

    function test_ES06_RemboursementEtReglement() public {
        SecureAuction auction = new SecureAuction(treasury, 1 days);
        vm.prank(alice);
        auction.bid{value: 5 ether}();
        vm.prank(bob);
        auction.bid{value: 6 ether}();
        vm.prank(alice);
        auction.withdrawRefund();
        assertEq(alice.balance, 100 ether);

        vm.expectRevert(SecureAuction.AuctionNotEnded.selector);
        auction.settle();
        vm.warp(block.timestamp + 1 days);
        auction.settle();
        vm.expectRevert(SecureAuction.AlreadySettled.selector);
        auction.settle();
        vm.prank(treasury);
        auction.withdrawRefund();
        assertEq(treasury.balance, 6 ether);
        assertEq(address(auction).balance, 0);
    }
}
