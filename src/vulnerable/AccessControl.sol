// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/// @title VulnerableToken - ES-02 Access Control
/// @notice LABORATOIRE UNIQUEMENT. Contrat volontairement vulnerable.
contract VulnerableToken is ERC20 {
    uint256 public constant BPS = 10_000;
    uint256 public feeBps;
    address public treasury;

    constructor(address treasury_) ERC20("EtherShield Lab", "ESL") {
        treasury = treasury_;
        feeBps = 100; // 1 %
    }

    // FAILLE : aucune verification de l'appelant sur trois fonctions critiques.
    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }

    function setFee(uint256 newFeeBps) external {
        feeBps = newFeeBps;
    }

    function setTreasury(address newTreasury) external {
        treasury = newTreasury;
    }

    function _update(address from, address to, uint256 amount) internal override {
        if (from == address(0) || to == address(0)) {
            super._update(from, to, amount);
            return;
        }
        uint256 fee = (amount * feeBps) / BPS;
        super._update(from, treasury, fee);
        super._update(from, to, amount - fee);
    }
}
