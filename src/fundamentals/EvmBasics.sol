// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title EvmBasics - module M1 : storage, evenements, msg.sender, payable
contract EvmBasics {
    uint256 public counter; // slot 0
    address public lastCaller; // slot 1 (20 octets)
    uint96 public packed; // slot 1 aussi : 20 + 12 = 32 octets
    mapping(address => uint256) public deposits; // slot 2 (valeur en keccak256(cle, 2))

    event Deposited(address indexed from, uint256 amount);

    function increment() external {
        counter += 1;
        lastCaller = msg.sender;
    }

    function setPacked(uint96 value) external {
        packed = value;
    }

    function deposit() external payable {
        deposits[msg.sender] += msg.value;
        emit Deposited(msg.sender, msg.value);
    }
}
