// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {SecureVault} from "../../src/secure/SecureVault.sol";
import {SecureToken} from "../../src/secure/SecureToken.sol";
import {SecureMultisig} from "../../src/secure/SecureMultisig.sol";
import {SecureBounty} from "../../src/secure/SecureBounty.sol";
import {SecureAuction} from "../../src/secure/SecureAuction.sol";
import {SigUtils} from "../helpers/SigUtils.sol";

contract FuzzTest is SigUtils {
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");
    address admin = makeAddr("admin");
    address treasury = makeAddr("treasury");

    function testFuzz_ES01_DepotPuisRetraitRendLeMontantExact(uint96 a, uint96 b) public {
        vm.assume(a > 0);
        SecureVault vault = new SecureVault();
        vm.deal(alice, a);
        vm.deal(bob, b);
        vm.prank(bob);
        vault.deposit{value: b}();
        vm.startPrank(alice);
        vault.deposit{value: a}();
        vault.withdrawAll();
        vm.stopPrank();
        assertEq(alice.balance, a);
        assertEq(address(vault).balance, b);
    }

    function testFuzz_ES02_SansRoleAucunChangement(address caller, uint256 fee, address newTreasury) public {
        vm.assume(caller != admin);
        SecureToken token = new SecureToken(admin, admin, admin, treasury);
        vm.startPrank(caller);
        vm.expectRevert();
        token.setFee(fee);
        vm.expectRevert();
        token.setTreasury(newTreasury);
        vm.expectRevert();
        token.mint(caller, 1);
        vm.stopPrank();
    }

    function testFuzz_ES02_TransfertConserveLOffre(uint256 amount, uint256 fee) public {
        SecureToken token = new SecureToken(admin, admin, admin, treasury);
        amount = bound(amount, 0, token.MAX_SUPPLY());
        fee = bound(fee, 0, token.MAX_FEE_BPS());
        vm.startPrank(admin);
        token.setFee(fee);
        token.mint(alice, amount);
        vm.stopPrank();
        vm.prank(alice);
        assertTrue(token.transfer(bob, amount));
        assertEq(token.balanceOf(bob) + token.balanceOf(treasury), amount);
        assertGe(token.balanceOf(bob), amount - (amount * 500) / 10_000);
    }

    function testFuzz_ES04_ParametreModifieInvalideLesSignatures(address to, uint96 amount, uint32 extra) public {
        vm.assume(to != address(0));
        vm.assume(to != bob || amount != 1 ether || extra != 0);
        SecureMultisig ms = new SecureMultisig(signers(), 2);
        vm.deal(address(ms), type(uint128).max);
        uint256 deadline = block.timestamp + 1 hours;
        bytes[] memory sigs = signAll(ms.transferDigest(bob, 1 ether, 0, deadline));
        vm.expectRevert(SecureMultisig.InvalidSigner.selector);
        ms.execute(payable(to), amount, deadline + extra, sigs);
    }

    function testFuzz_ES05_ReveleurDifferentRejete(address thief, bytes32 salt) public {
        vm.assume(thief != alice);
        SecureBounty bounty = new SecureBounty(keccak256("satoshi"));
        bytes32 hash = bounty.commitmentOf(alice, "satoshi", salt);
        vm.startPrank(thief);
        bounty.commit(hash);
        vm.roll(block.number + 5);
        vm.expectRevert(SecureBounty.BadReveal.selector);
        bounty.reveal("satoshi", salt);
        vm.stopPrank();
    }

    function testFuzz_ES06_SurenchereToujoursPossible(uint96 first, uint96 second) public {
        first = uint96(bound(first, 1, type(uint96).max - 1));
        second = uint96(bound(second, uint256(first) + 1, type(uint96).max));
        SecureAuction auction = new SecureAuction(treasury, 1 days);
        vm.deal(alice, first);
        vm.deal(bob, second);
        vm.prank(alice);
        auction.bid{value: first}();
        vm.prank(bob);
        auction.bid{value: second}();
        assertEq(auction.pendingReturns(alice), first);
        assertEq(address(auction).balance, uint256(first) + second);
    }
}
