// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20, SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import "./BaseErrors.sol";
import {IUniswapV2Router} from "./interfaces/IUniswapV2Router.sol";
import {UniswapV2Library} from "./libraries/UniswapV2Library.sol";
import {IUniswapV2Pair} from "./interfaces/IUniswapV2Pair.sol";

contract UniswapV2Router is IUniswapV2Router {
    using SafeERC20 for IERC20;

    address public immutable i_factory;

    modifier ensure(uint32 deadline) {
        if (deadline < block.timestamp) revert Expired();
        _;
    }

    constructor(address factory) {
        i_factory = factory;
    }

    // -------------------- external -------------------- //
    function swapExactTokensForTokens(
        uint256 amountIn, // the amount of token in
        uint256 amountOutMin, // the minimum amount of token out can accept
        address[] calldata tokens, // swap tokens, allows over two tokens
        address to, // the amount out want sent to
        uint32 deadline // ?
    ) external override ensure(deadline) returns (uint256[] memory amounts) {
        amounts = UniswapV2Library.getAmountsOut(i_factory, amountIn, tokens);
        if (amounts[amounts.length - 1] < amountOutMin) revert InsufficientAmount();

        (address pair,,) = UniswapV2Library.sortPairFor(i_factory, tokens[0], tokens[1]);
        IERC20(tokens[0]).safeTransfer(pair, amounts[0]);

        _swap(amounts, tokens, to);
    }

    function swapTokensForExactTokens(
        uint256 amountOut,
        uint256 amountInMax,
        address[] calldata tokens,
        address to,
        uint32 deadline
    ) external override ensure(deadline) returns (uint256[] memory amounts) {
        amounts = UniswapV2Library.getAmountsIn(i_factory, amountOut, tokens);
        if (amounts[0] > amountInMax) revert ExcessiveAmount();

        (address pair,,) = UniswapV2Library.sortPairFor(i_factory, tokens[0], tokens[1]);
        IERC20(tokens[0]).safeTransfer(pair, amounts[0]);

        _swap(amounts, tokens, to);
    }

    // -------------------- internal -------------------- //
    function _swap(uint256[] memory amounts, address[] memory tokens, address to) internal {
        for (uint256 i = 0; i < tokens.length - 1; i++) {
            // tokenIn = tokens[i], tokenOut = tokens[i + 1];
            (address pair, address token0,) = UniswapV2Library.sortPairFor(i_factory, tokens[i], tokens[i + 1]);
            // amountOut = amounts[i + 1];
            (uint256 amount0Out, uint256 amount1Out) =
                tokens[i] == token0 ? (uint256(0), amounts[i + 1]) : (amounts[i + 1], uint256(0));

            address _to;
            if (i == tokens.length - 2) {
                _to = to;
            } else {
                (_to,,) = UniswapV2Library.sortPairFor(i_factory, tokens[i + 1], tokens[i + 2]);
            }
            IUniswapV2Pair(pair).swap(amount0Out, amount1Out, _to, new bytes(0));
        }
    }
}
