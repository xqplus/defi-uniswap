// SPDX-License-Identifier: SEE LICENSE IN LICENSE
pragma solidity ^0.8.24;

import {Test, console} from "forge-std/Test.sol";

import {UniswapV2Pair} from "../../src/v2/UniswapV2Pair.sol";

contract UniswapV2PairTest is Test {
    function setUp() public {
        // TODO
    }

    function test_PrintBytecodeHash() public pure {
        bytes32 hash = keccak256(type(UniswapV2Pair).creationCode);
        console.log("BYTECODE_HASH");
        console.logBytes32(hash);
    }
}
