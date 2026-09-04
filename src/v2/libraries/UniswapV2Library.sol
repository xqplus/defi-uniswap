// SPDX-License-Identifier: SEE LICENSE IN LICENSE
pragma solidity ^0.8.24;

import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";

import "../BaseErrors.sol";
import {IUniswapV2Pair, UniswapV2Pair} from "../UniswapV2Pair.sol";

library UniswapV2Library {
    // NOTE: Once UniswapV2Pair.sol have any changes, must reset it.
    bytes32 private constant BYTECODE_HASH = 0xbfb2959a675f4a3485f74edc9fef7f0ac3d8d005680cffd86f14c32acb8453e1;

    function getAmountsOut(address factory, uint256 amountIn, address[] memory tokens)
        internal
        view
        returns (uint256[] memory amounts)
    {
        if (tokens.length < 2) revert InvalidArrayLength();
        amounts = new uint256[](tokens.length);
        amounts[0] = amountIn;
        for (uint256 i = 0; i < tokens.length - 1; i++) {
            (uint256 reserveIn, uint256 reserveOut) = getReserves(factory, tokens[i], tokens[i + 1]);
            amounts[i + 1] = getAmountOut(amounts[i], reserveIn, reserveOut);
        }
    }

    function getAmountsIn(address factory, uint256 amountOut, address[] memory tokens)
        internal
        view
        returns (uint256[] memory amounts)
    {
        if (tokens.length < 2) revert InvalidArrayLength();
        amounts = new uint256[](tokens.length);
        amounts[amounts.length - 1] = amountOut;
        for (uint256 i = tokens.length - 1; i > 0; i--) {
            (uint256 reserveIn, uint256 reserveOut) = getReserves(factory, tokens[i - 1], tokens[i]);
            amounts[i - 1] = getAmountIn(amounts[i], reserveIn, reserveOut);
        }
    }

    function getReserves(address factory, address tokenA, address tokenB)
        internal
        view
        returns (uint256 reserveA, uint256 reserveB)
    {
        (address pair, address token0,) = sortPairFor(factory, tokenA, tokenB);
        (uint256 reserve0, uint256 reserve1,) = IUniswapV2Pair(pair).getReserves();
        (reserveA, reserveB) = tokenA == token0 ? (reserve0, reserve1) : (reserve1, reserve0);
    }

    function sortPairFor(address factory, address tokenA, address tokenB)
        internal
        pure
        returns (address pair, address token0, address token1)
    {
        if (tokenA == tokenB) revert IdenticalAddress();
        (token0, token1) = tokenA < tokenB ? (tokenA, tokenB) : (tokenB, tokenA);
        if (token0 == address(0)) revert ZeroAddress();

        bytes32 hash = keccak256(
            abi.encodePacked(bytes1(0xff), factory, keccak256(abi.encodePacked(token0, token1)), BYTECODE_HASH)
        );
        pair = address(uint160(uint256(hash)));
    }

    // `dy` with fee: `dy = y0 * dx * (1 - f) / (x0 + dx * (1 - f))`
    // dy -> amountOut
    // dx -> amountIn
    // y0 -> reserveOut
    // x0 -> reserveIn
    // f -> 0.3%
    function getAmountOut(uint256 amountIn, uint256 reserveIn, uint256 reserveOut)
        internal
        pure
        returns (uint256 amountOut)
    {
        if (amountIn == 0) revert InsufficientAmount();
        if (reserveIn == 0 || reserveOut == 0) revert InsufficientLiquidity();
        // dx * (1 - f) * 1000
        uint256 amountInWithFee = amountIn * 997;
        // y0 * dx * (1 - f) * 1000
        uint256 numerator = reserveOut * amountInWithFee;
        // (x0 + dx * (1 - f)) * 1000 => x0 * 1000 + dx * (1 - f) * 1000
        uint256 denominator = reserveIn * 1000 + amountInWithFee;
        amountOut = numerator / denominator;
    }

    // without fee: dx = (x0 * dy) / (y0 - dy)
    // with fee: dx = (x0 * dy) / ((y0 - dy) * (1 - f))
    // => dx = (x0 * dy * 1000) / ((y0 - dy) * 997)
    function getAmountIn(uint256 amountOut, uint256 reserveIn, uint256 reserveOut)
        internal
        pure
        returns (uint256 amountIn)
    {
        if (amountOut == 0) revert InsufficientAmount();
        if (reserveIn == 0 || reserveOut == 0) revert InsufficientLiquidity();
        uint256 numerator = reserveIn * amountOut * 1000;
        uint256 denominator = (reserveOut - amountOut) * 997;
        amountIn = numerator / denominator;
    }

    // y0 / x0 = (y0 + dy) / (x0 + dx)
    // => y0 / x0 = dy / dx
    // => dy = y0 * dx / x0
    function quote(uint256 amountA, uint256 reserveA, uint256 reserveB) internal pure returns (uint256 amountB) {
        if (amountA == 0) revert InsufficientAmount();
        if (reserveA == 0 || reserveB == 0) revert InsufficientLiquidity();
        amountB = reserveB * amountA / reserveA;
    }
}
