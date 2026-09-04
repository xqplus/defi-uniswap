// SPDX-License-Identifier: SEE LICENSE IN LICENSE
pragma solidity ^0.8.24;

import {IERC20, SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import "./BaseErrors.sol";
import {IUniswapV2Router} from "./interfaces/IUniswapV2Router.sol";
import {UniswapV2Library} from "./libraries/UniswapV2Library.sol";
import {IUniswapV2Pair} from "./interfaces/IUniswapV2Pair.sol";
import {IUniswapV2Factory} from "./interfaces/IUniswapV2Factory.sol";

contract UniswapV2Router is IUniswapV2Router {
    using SafeERC20 for IERC20;

    address private immutable i_factory;

    modifier ensure(uint32 deadline) {
        uint256 timestamp = block.timestamp; // To avoid compile warning
        if (deadline < timestamp) revert Expired();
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
        uint32 deadline
    ) external override ensure(deadline) returns (uint256[] memory amounts) {
        amounts = UniswapV2Library.getAmountsOut(i_factory, amountIn, tokens);
        if (amounts[amounts.length - 1] < amountOutMin) revert InsufficientAmount();

        (address pair,,) = UniswapV2Library.sortPairFor(i_factory, tokens[0], tokens[1]);
        IERC20(tokens[0]).safeTransferFrom(msg.sender, pair, amounts[0]);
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
        IERC20(tokens[0]).safeTransferFrom(msg.sender, pair, amounts[0]);
        _swap(amounts, tokens, to);
    }

    function addLiquidity(AddLiquidityRequest calldata req) // use struct to avoid stack too deep errors
        external
        override
        ensure(req.deadline)
        returns (uint256 amountA, uint256 amountB, uint256 liquidity)
    {
        // Create pair contract if not find by tokenA and tokenB
        address pair;
        uint256 reserveA;
        uint256 reserveB;
        { // scope for token0 and token1, avoid stack too deep errors
            address token0;
            address token1;
            (pair, token0, token1) = UniswapV2Library.sortPairFor(i_factory, req.tokenA, req.tokenB);
            if (pair.code.length == 0) IUniswapV2Factory(i_factory).createPair(token0, token1);
            (uint256 reserve0, uint256 reserve1,) = IUniswapV2Pair(pair).getReserves();
            (reserveA, reserveB) = req.tokenA == token0 ? (reserve0, reserve1) : (reserve1, reserve0);
        }

        if (reserveA == 0 && reserveB == 0) {
            // new pair
            (amountA, amountB) = (req.amountADesired, req.amountBDesired);
        } else {
            uint256 amountBOptimal = UniswapV2Library.quote(req.amountADesired, reserveA, reserveB);
            if (amountBOptimal <= req.amountBDesired) {
                if (amountBOptimal < req.amountBMin) revert InsufficientAmount();
                (amountA, amountB) = (req.amountADesired, amountBOptimal);
            } else {
                uint256 amountAOptimal = UniswapV2Library.quote(req.amountBDesired, reserveB, reserveA);
                if (amountAOptimal > req.amountADesired) revert ExcessiveAmount();
                if (amountAOptimal < req.amountAMin) revert InsufficientAmount();
                (amountA, amountB) = (amountAOptimal, req.amountBDesired);
            }
        }

        IERC20(req.tokenA).safeTransferFrom(msg.sender, pair, amountA);
        IERC20(req.tokenB).safeTransferFrom(msg.sender, pair, amountB);
        liquidity = IUniswapV2Pair(pair).mint(req.to);
    }

    function removeLiquidity(
        address tokenA,
        address tokenB,
        uint256 liquidity,
        uint256 amountAMin,
        uint256 amountBMin,
        address to,
        uint32 deadline
    ) external override ensure(deadline) returns (uint256 amountA, uint256 amountB) {
        (address pair, address token0,) = UniswapV2Library.sortPairFor(i_factory, tokenA, tokenB);
        IERC20(pair).safeTransferFrom(msg.sender, pair, liquidity);
        (uint256 amount0, uint256 amount1) = IUniswapV2Pair(pair).burn(to);
        (amountA, amountB) = tokenA == token0 ? (amount0, amount1) : (amount1, amount0);
        if (amountA < amountAMin || amountB < amountBMin) revert InsufficientAmount();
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
