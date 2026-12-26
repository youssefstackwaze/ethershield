// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Ownable, Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";

/// @title SecureWallet - correction ES-03
/// @notice Authentification par msg.sender, transfert de propriete en deux etapes.
contract SecureWallet is Ownable2Step {
    event Sent(address indexed to, uint256 amount);

    error ZeroAddress();
    error TransferFailed();

    constructor(address owner_) payable Ownable(owner_) {}

    receive() external payable {}

    function transferTo(address payable to, uint256 amount) external onlyOwner {
        if (to == address(0)) revert ZeroAddress();
        emit Sent(to, amount);
        (bool ok,) = to.call{value: amount}("");
        if (!ok) revert TransferFailed();
    }
}
