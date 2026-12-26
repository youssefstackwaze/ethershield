// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {EvmBasics} from "../src/fundamentals/EvmBasics.sol";

/// Module M1 : observer l'EVM (storage, evenements, msg.sender, payable, gas).
contract FundamentalsTest is Test {
    EvmBasics basics;
    address alice = makeAddr("alice");

    function setUp() public {
        basics = new EvmBasics();
        vm.deal(alice, 10 ether);
    }

    function test_Storage_SlotsEtPacking() public {
        vm.prank(alice);
        basics.increment();
        basics.setPacked(7);
        assertEq(uint256(vm.load(address(basics), bytes32(uint256(0)))), 1);
        // slot 1 : 12 octets de packed (poids fort) + 20 octets d'adresse
        uint256 slot1 = uint256(vm.load(address(basics), bytes32(uint256(1))));
        assertEq(address(uint160(slot1)), alice);
        assertEq(slot1 >> 160, 7);
    }

    function test_Storage_MappingSlot() public {
        vm.prank(alice);
        basics.deposit{value: 3 ether}();
        bytes32 slot = keccak256(abi.encode(alice, uint256(2)));
        assertEq(uint256(vm.load(address(basics), slot)), 3 ether);
    }

    function test_Evenement_EtPayable() public {
        vm.expectEmit(true, false, false, true, address(basics));
        emit EvmBasics.Deposited(alice, 1 ether);
        vm.prank(alice);
        basics.deposit{value: 1 ether}();
        assertEq(address(basics).balance, 1 ether);
    }

    /// Ecrire dans un slot vide (0 -> non nul) coute plus cher que modifier un slot deja rempli.
    function test_Gas_PremiereEcriturePlusChere() public {
        basics.setPacked(1);
        vm.cool(address(basics));
        uint256 g = gasleft();
        basics.increment(); // counter : 0 -> 1
        uint256 first = g - gasleft();
        vm.cool(address(basics));
        g = gasleft();
        basics.increment(); // counter : 1 -> 2
        uint256 second = g - gasleft();
        emit log_named_uint("gas 0 -> 1", first);
        emit log_named_uint("gas 1 -> 2", second);
        assertGt(first, second);
    }
}
