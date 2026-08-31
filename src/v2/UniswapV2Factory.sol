// SPDX-License-Identifier: SEE LICENSE IN LICENSE
pragma solidity ^0.8.24;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

import "./BaseErrors.sol";
import {IUniswapV2Factory} from "./interfaces/IUniswapV2Factory.sol";
import {UniswapV2Library} from "./libraries/UniswapV2Library.sol";
import {IUniswapV2Pair, UniswapV2Pair} from "./UniswapV2Pair.sol";

contract UniswapV2Factory is IUniswapV2Factory, Ownable {
    address private s_feeTo;

    event PairCreated(address indexed token0, address indexed token1, address pair);

    constructor() Ownable(msg.sender) {}

    function createPair(address tokenA, address tokenB) external override returns (address pair) {
        (address p, address token0, address token1) = UniswapV2Library.sortPairFor(address(this), tokenA, tokenB);
        if (p.code.length > 0) revert AddressExist();

        bytes memory bytecode = type(UniswapV2Pair).creationCode;
        bytes32 salt = keccak256(abi.encodePacked(token0, token1));
        assembly {
            // 32: skip 4 bytes that stores data length
            pair := create2(0, add(bytecode, 32), mload(bytecode), salt)
        }
        if (pair == address(0)) revert Create2Failed();

        IUniswapV2Pair(pair).initialize(token0, token1);
        // ... needs store tokens-pair mapping ?
        emit PairCreated(token0, token1, pair);
    }

    function setFeeTo(address feeTo) public override onlyOwner {
        s_feeTo = feeTo;
    }

    function getFeeTo() public view override returns (address feeTo) {
        feeTo = s_feeTo;
    }
}
