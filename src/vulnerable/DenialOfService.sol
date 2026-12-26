// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title VulnerableAuction - ES-06 Denial of Service
/// @notice LABORATOIRE UNIQUEMENT. Contrat volontairement vulnerable.
contract VulnerableAuction {
    address public highestBidder;
    uint256 public highestBid;

    function bid() external payable {
        require(msg.value > highestBid, "bid too low");
        address previousBidder = highestBidder;
        uint256 previousBid = highestBid;
        highestBidder = msg.sender;
        highestBid = msg.value;

        if (previousBidder != address(0)) {
            // FAILLE : le remboursement "push" conditionne la nouvelle enchere.
            // Un encherisseur qui refuse l'ETH bloque tous les suivants.
            (bool ok,) = previousBidder.call{value: previousBid}("");
            require(ok, "refund failed");
        }
    }
}
