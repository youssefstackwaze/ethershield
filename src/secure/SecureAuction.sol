// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @title SecureAuction - correction ES-06
/// @notice Modele "pull payment" : chacun retire son propre remboursement.
contract SecureAuction is ReentrancyGuard {
    address public immutable seller;
    uint256 public immutable endTime;
    address public highestBidder;
    uint256 public highestBid;
    bool public settled;
    mapping(address => uint256) public pendingReturns;

    event NewBid(address indexed bidder, uint256 amount);
    event Refunded(address indexed bidder, uint256 amount);
    event Settled(address indexed winner, uint256 amount);

    error ZeroAddress();
    error AuctionEnded();
    error AuctionNotEnded();
    error AlreadySettled();
    error BidTooLow();
    error NothingToWithdraw();
    error TransferFailed();

    constructor(address seller_, uint256 duration) {
        if (seller_ == address(0)) revert ZeroAddress();
        seller = seller_;
        endTime = block.timestamp + duration;
    }

    function bid() external payable {
        if (block.timestamp >= endTime) revert AuctionEnded();
        if (msg.value <= highestBid) revert BidTooLow();
        if (highestBidder != address(0)) {
            // Simple ecriture comptable : aucun appel externe ici.
            pendingReturns[highestBidder] += highestBid;
        }
        highestBidder = msg.sender;
        highestBid = msg.value;
        emit NewBid(msg.sender, msg.value);
    }

    function withdrawRefund() external nonReentrant {
        uint256 amount = pendingReturns[msg.sender];
        if (amount == 0) revert NothingToWithdraw();
        pendingReturns[msg.sender] = 0;
        emit Refunded(msg.sender, amount);
        (bool ok,) = msg.sender.call{value: amount}("");
        if (!ok) revert TransferFailed();
    }

    /// @notice Credite le vendeur, qui retire ensuite via withdrawRefund().
    function settle() external {
        if (block.timestamp < endTime) revert AuctionNotEnded();
        if (settled) revert AlreadySettled();
        settled = true;
        pendingReturns[seller] += highestBid;
        emit Settled(highestBidder, highestBid);
    }
}
