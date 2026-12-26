// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";

/// @dev Trois signataires fictifs, cles derivees de libelles (makeAddrAndKey). Aucune cle reelle.
abstract contract SigUtils is Test {
    uint256[] internal keys;
    address[] internal addrs;

    constructor() {
        string[3] memory labels = ["signer1", "signer2", "signer3"];
        for (uint256 i = 0; i < 3; i++) {
            (address a, uint256 k) = makeAddrAndKey(labels[i]);
            addrs.push(a);
            keys.push(k);
        }
        // tri par adresse croissante, exige par execute()
        for (uint256 i = 0; i < 3; i++) {
            for (uint256 j = i + 1; j < 3; j++) {
                if (addrs[j] < addrs[i]) {
                    (addrs[i], addrs[j]) = (addrs[j], addrs[i]);
                    (keys[i], keys[j]) = (keys[j], keys[i]);
                }
            }
        }
    }

    function signers() internal view returns (address[] memory) {
        return addrs;
    }

    /// @dev Signatures des deux premiers signataires (seuil = 2).
    function signAll(bytes32 digest) internal view returns (bytes[] memory sigs) {
        sigs = new bytes[](2);
        sigs[0] = signWith(keys[0], digest);
        sigs[1] = signWith(keys[1], digest);
    }

    function signWith(uint256 key, bytes32 digest) internal pure returns (bytes memory) {
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(key, digest);
        return abi.encodePacked(r, s, v);
    }
}
