// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title VulnerableVault - ES-01 Reentrancy
/// @notice LABORATOIRE UNIQUEMENT. Contrat volontairement vulnerable.
contract VulnerableVault {
    mapping(address => uint256) public balances;

    function deposit() external payable {
        balances[msg.sender] += msg.value;
    }

    function withdrawAll() external {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "no balance");

        // FAILLE : l'appel externe precede la mise a jour de l'etat.
        // Le destinataire peut rappeler withdrawAll() avec son solde encore intact.
        (bool ok,) = msg.sender.call{value: amount}("");
        require(ok, "transfer failed");

        balances[msg.sender] = 0;
    }
}
