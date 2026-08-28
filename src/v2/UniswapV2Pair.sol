// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20, SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import "./BaseErrors.sol";
import {IUniswapV2Pair} from "./interfaces/IUniswapV2Pair.sol";
import {IUniswapV2Callee} from "./interfaces/IUniswapV2Callee.sol";

contract UniswapV2Pair is IUniswapV2Pair {
    using SafeERC20 for IERC20;

    address private immutable i_factory;

    uint112 private s_reserve0;
    uint112 private s_reserve1;
    uint32 private s_blockTimestampLast;
    // 1: unlock 2: locked
    // avoid use 0 to gas saving
    uint8 private s_lock = 1;
    // core: each pair contract have two tokens that are used to swap with each other
    address public s_token0;
    address public s_token1;

    event Swap(
        address indexed sender,
        uint256 amount0In,
        uint256 amount1In,
        uint256 amount0Out,
        uint256 amount1Out,
        address indexed to
    );

    modifier lock() {
        if (s_lock == 2) revert Locked();
        s_lock = 2;
        _;
        s_lock = 1;
    }

    constructor() {
        i_factory = msg.sender;
    }

    // -------------------- external -------------------- //
    function initialize(address token0, address token1) external override {
        if (msg.sender != i_factory) revert Forbidden();
        s_token0 = token0;
        s_token1 = token1;
    }

    function swap(uint256 amount0Out, uint256 amount1Out, address to, bytes calldata data) external override lock {
        if (amount0Out == 0 && amount1Out == 0) revert InsufficientAmount();
        (uint112 reserve0, uint112 reserve1,) = getReserves(); // gas saving
        if (amount0Out >= reserve0 || amount1Out >= reserve1) revert InsufficientLiquidity();

        uint256 balance0;
        uint256 balance1;
        { // scope for token0 and token1, avoid stack too deep errors
            (address token0, address token1) = (s_token0, s_token1);
            if (to == token0 || to == token1) revert InvalidToAddress();

            if (amount0Out > 0) IERC20(token0).safeTransfer(to, amount0Out);
            if (amount1Out > 0) IERC20(token1).safeTransfer(to, amount1Out);
            // core to flash swap
            if (data.length > 0) IUniswapV2Callee(to).uniswapV2Call(msg.sender, amount0Out, amount1Out, data);

            balance0 = IERC20(token0).balanceOf(address(this));
            balance1 = IERC20(token1).balanceOf(address(this));
        }

        uint256 amount0In = balance0 > reserve0 - amount0Out ? balance0 - (reserve0 - amount0Out) : 0;
        uint256 amount1In = balance1 > reserve1 - amount1Out ? balance1 - (reserve1 - amount1Out) : 0;
        if (amount0In == 0 && amount1In == 0) revert InsufficientAmount();

        { // avoid stack too deep errors
            // ensure x1 * y1 >= x0 * y0
            // for x in, y out:
            //     x1 = balance(x) - dx * 0.3%, because pair contract will retain 0.3% of amount in as fee
            //     y1 = balance(y)
            uint256 balance0Adjusted = balance0 * 1000 - amount0In * 3;
            uint256 balance1Adjusted = balance1 * 1000 - amount1In * 3; // for x in, y out, amount1In = 0, result is balance1
            if (balance0Adjusted * balance1Adjusted < uint256(reserve0) * uint256(reserve1) * 1000 ** 2) {
                revert InvalidK();
            }
        }

        _update(balance0, balance1, reserve0, reserve1);
        emit Swap(msg.sender, amount0In, amount1In, amount0Out, amount1Out, to);
    }

    // -------------------- public -------------------- //
    function getReserves()
        public
        view
        override
        returns (uint112 reserve0, uint112 reserve1, uint32 blockTimestampLast)
    {
        reserve0 = s_reserve0;
        reserve1 = s_reserve1;
        blockTimestampLast = s_blockTimestampLast;
    }

    // -------------------- private -------------------- //
    function _update(uint256 balance0, uint256 balance1, uint112 reserve0, uint112 reserve1) private {
        // TODO
    }
}
