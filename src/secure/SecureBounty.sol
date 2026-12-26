// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title SecureBounty - correction ES-05
/// @notice Commit-reveal : l'engagement est lie a msg.sender et doit preceder la revelation.
contract SecureBounty {
    uint256 public constant REVEAL_DELAY = 5; // blocs

    struct Commitment {
        bytes32 hash;
        uint256 blockNumber;
    }

    bytes32 public immutable target;
    address public winner;
    mapping(address => Commitment) public commitments;

    event Committed(address indexed player, bytes32 hash);
    event Solved(address indexed winner, uint256 reward);

    error AlreadySolved();
    error NoCommitment();
    error TooEarly();
    error BadReveal();
    error WrongAnswer();
    error TransferFailed();

    constructor(bytes32 target_) payable {
        target = target_;
    }

    function commitmentOf(address player, string calldata answer, bytes32 salt) public pure returns (bytes32) {
        return keccak256(abi.encode(player, answer, salt));
    }

    function commit(bytes32 hash) external {
        if (winner != address(0)) revert AlreadySolved();
        commitments[msg.sender] = Commitment(hash, block.number);
        emit Committed(msg.sender, hash);
    }

    function reveal(string calldata answer, bytes32 salt) external {
        if (winner != address(0)) revert AlreadySolved();
        Commitment memory c = commitments[msg.sender];
        if (c.hash == bytes32(0)) revert NoCommitment();
        if (block.number < c.blockNumber + REVEAL_DELAY) revert TooEarly();
        if (commitmentOf(msg.sender, answer, salt) != c.hash) revert BadReveal();
        if (keccak256(bytes(answer)) != target) revert WrongAnswer();

        winner = msg.sender;
        uint256 reward = address(this).balance;
        emit Solved(msg.sender, reward);
        (bool ok,) = msg.sender.call{value: reward}("");
        if (!ok) revert TransferFailed();
    }
}
