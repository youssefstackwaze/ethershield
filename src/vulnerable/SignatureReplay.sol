// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

/// @title VulnerableMultisig - ES-04 Signature Replay
/// @notice LABORATOIRE UNIQUEMENT. Contrat volontairement vulnerable.
contract VulnerableMultisig {
    mapping(address => bool) public isSigner;
    uint256 public immutable threshold;

    constructor(address[] memory signers, uint256 threshold_) payable {
        for (uint256 i = 0; i < signers.length; i++) {
            isSigner[signers[i]] = true;
        }
        threshold = threshold_;
    }

    receive() external payable {}

    function messageHash(address to, uint256 amount) public pure returns (bytes32) {
        // FAILLE : ni nonce, ni expiration, ni adresse du contrat, ni chainId.
        return MessageHashUtils.toEthSignedMessageHash(keccak256(abi.encode(to, amount)));
    }

    /// @param signatures triees par adresse de signataire croissante
    function execute(address payable to, uint256 amount, bytes[] calldata signatures) external {
        require(signatures.length >= threshold, "not enough signatures");
        bytes32 digest = messageHash(to, amount);
        address last = address(0);
        for (uint256 i = 0; i < signatures.length; i++) {
            address signer = ECDSA.recover(digest, signatures[i]);
            require(signer > last && isSigner[signer], "invalid signer");
            last = signer;
        }
        (bool ok,) = to.call{value: amount}("");
        require(ok, "transfer failed");
    }
}
