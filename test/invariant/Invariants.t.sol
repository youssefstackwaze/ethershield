// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {SecureVault} from "../../src/secure/SecureVault.sol";
import {SecureAuction} from "../../src/secure/SecureAuction.sol";
import {SecureToken} from "../../src/secure/SecureToken.sol";
import {ReentrantDepositor, IVault} from "../helpers/LabActors.sol";

contract VaultHandler is Test {
    SecureVault public vault;
    ReentrantDepositor public actor;
    address[3] public users = [makeAddr("u1"), makeAddr("u2"), makeAddr("u3")];
    uint256 public calls;

    constructor(SecureVault v) {
        vault = v;
        actor = new ReentrantDepositor(IVault(address(v)));
    }

    function deposit(uint256 who, uint96 amount) external {
        address u = users[who % 3];
        vm.deal(u, amount);
        vm.prank(u);
        vault.deposit{value: amount}();
        calls++;
    }

    function withdraw(uint256 who) external {
        address u = users[who % 3];
        if (vault.balances(u) == 0) return;
        vm.prank(u);
        vault.withdrawAll();
        calls++;
    }

    function reenter(uint96 amount) external {
        vm.assume(amount > 0);
        vm.deal(address(this), amount);
        try actor.run{value: amount}() {} catch {}
        calls++;
    }

    function owed() external view returns (uint256 total) {
        for (uint256 i = 0; i < 3; i++) {
            total += vault.balances(users[i]);
        }
        total += vault.balances(address(actor));
    }
}

contract AuctionHandler is Test {
    SecureAuction public auction;
    address public seller;
    address[3] public users = [makeAddr("b1"), makeAddr("b2"), makeAddr("b3")];

    constructor(SecureAuction a, address s) {
        auction = a;
        seller = s;
    }

    function bid(uint256 who, uint256 extra) external {
        if (block.timestamp >= auction.endTime()) return;
        extra = bound(extra, 1, 100 ether);
        uint256 amount = auction.highestBid() + extra;
        address u = users[who % 3];
        vm.deal(u, amount);
        vm.prank(u);
        auction.bid{value: amount}();
    }

    function refund(uint256 who) external {
        address u = who % 4 == 3 ? seller : users[who % 4];
        if (auction.pendingReturns(u) == 0) return;
        vm.prank(u);
        auction.withdrawRefund();
    }

    function settle(uint256 seed) external {
        // rarement, pour laisser vivre les encheres
        if (seed % 20 != 0 || auction.settled()) return;
        vm.warp(auction.endTime());
        auction.settle();
    }

    function owed() external view returns (uint256 total) {
        for (uint256 i = 0; i < 3; i++) {
            total += auction.pendingReturns(users[i]);
        }
        total += auction.pendingReturns(seller);
        if (!auction.settled()) total += auction.highestBid();
    }
}

contract TokenHandler is Test {
    SecureToken public token;

    constructor() {
        token = new SecureToken(address(this), address(this), address(this), makeAddr("treasury"));
    }

    function mint(address to, uint256 amount) external {
        vm.assume(to != address(0));
        token.mint(to, bound(amount, 0, 2_000_000 ether));
    }

    function setFee(uint256 fee) external {
        token.setFee(bound(fee, 0, 1_000));
    }
}

contract InvariantsTest is Test {
    VaultHandler vaultHandler;
    AuctionHandler auctionHandler;
    TokenHandler tokenHandler;

    function setUp() public {
        vaultHandler = new VaultHandler(new SecureVault());
        address seller = makeAddr("seller");
        auctionHandler = new AuctionHandler(new SecureAuction(seller, 1 days), seller);
        tokenHandler = new TokenHandler();
        targetContract(address(vaultHandler));
        targetContract(address(auctionHandler));
        targetContract(address(tokenHandler));
    }

    /// Le vault peut toujours honorer tous ses depots.
    function invariant_VaultSolvable() public view {
        assertEq(address(vaultHandler.vault()).balance, vaultHandler.owed());
    }

    /// L'enchere detient exactement ce qu'elle doit (remboursements + meilleure offre).
    function invariant_EnchereSolvable() public view {
        assertEq(address(auctionHandler.auction()).balance, auctionHandler.owed());
    }

    /// Bornes du token : frais et offre plafonnes, quoi que fassent les roles.
    function invariant_TokenBorne() public view {
        SecureToken t = tokenHandler.token();
        assertLe(t.feeBps(), t.MAX_FEE_BPS());
        assertLe(t.totalSupply(), t.MAX_SUPPLY());
    }
}
