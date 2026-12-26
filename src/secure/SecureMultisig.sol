// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {EIP712} from "@openzeppelin/contracts/utils/cryptography/EIP712.sol";

/// @title SecureMultisig - correction ES-04
/// @notice Signatures EIP-712 : nonce, expiration et separation de domaine (chainId + adresse).
contract SecureMultisig is EIP712 {
    bytes32 public constant TRANSFER_TYPEHASH =
        keccak256("Transfer(address to,uint256 amount,uint256 nonce,uint256 deadline)");

    mapping(address => bool) public isSigner;
    uint256 public immutable threshold;
    uint256 public nonce;

    event Executed(uint256 indexed nonce, address indexed to, uint256 amount);

    error BadConfig();
    error ZeroAddress();
    error Expired();
    error NotEnoughSignatures();
    error InvalidSigner();
    error TransferFailed();

    constructor(address[] memory signers, uint256 threshold_) payable EIP712("EtherShieldMultisig", "1") {
        if (threshold_ == 0 || threshold_ > signers.length) revert BadConfig();
        for (uint256 i = 0; i < signers.length; i++) {
            if (signers[i] == address(0) || isSigner[signers[i]]) revert BadConfig();
            isSigner[signers[i]] = true;
        }
        threshold = threshold_;
    }

    receive() external payable {}

    function transferDigest(address to, uint256 amount, uint256 nonce_, uint256 deadline)
        public
        view
        returns (bytes32)
    {
        return _hashTypedDataV4(keccak256(abi.encode(TRANSFER_TYPEHASH, to, amount, nonce_, deadline)));
    }

    /// @param signatures triees par adresse de signataire croissante (interdit les doublons)
    function execute(address payable to, uint256 amount, uint256 deadline, bytes[] calldata signatures) external {
        if (to == address(0)) revert ZeroAddress();
        if (block.timestamp > deadline) revert Expired();
        if (signatures.length < threshold) revert NotEnoughSignatures();

        uint256 current = nonce;
        bytes32 digest = transferDigest(to, amount, current, deadline);
        address last = address(0);
        for (uint256 i = 0; i < signatures.length; i++) {
            address signer = ECDSA.recover(digest, signatures[i]);
            if (signer <= last || !isSigner[signer]) revert InvalidSigner();
            last = signer;
        }

        // Le nonce est consomme avant l'appel externe.
        nonce = current + 1;
        emit Executed(current, to, amount);

        (bool ok,) = to.call{value: amount}("");
        if (!ok) revert TransferFailed();
    }
}
