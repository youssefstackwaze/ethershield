// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title VulnerableWallet - ES-03 Authentification par tx.origin
/// @notice LABORATOIRE UNIQUEMENT. Contrat volontairement vulnerable.
contract VulnerableWallet {
    address public owner;

    constructor() payable {
        owner = msg.sender;
    }

    receive() external payable {}

    function transferTo(address payable to, uint256 amount) external {
        // FAILLE : tx.origin designe l'EOA a l'origine de la transaction, pas l'appelant direct.
        require(tx.origin == owner, "not owner");
        (bool ok,) = to.call{value: amount}("");
        require(ok, "transfer failed");
    }
}
