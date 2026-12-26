// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title VulnerableBounty - ES-05 Front-running / MEV
/// @notice LABORATOIRE UNIQUEMENT. Contrat volontairement vulnerable.
contract VulnerableBounty {
    bytes32 public immutable target;
    address public winner;

    constructor(bytes32 target_) payable {
        target = target_;
    }

    function solve(string calldata answer) external {
        require(winner == address(0), "already solved");
        // FAILLE : la reponse est lisible en clair dans le mempool avant son inclusion,
        // et rien ne la lie a celui qui l'a trouvee.
        require(keccak256(bytes(answer)) == target, "wrong answer");
        winner = msg.sender;
        (bool ok,) = msg.sender.call{value: address(this).balance}("");
        require(ok, "transfer failed");
    }
}
