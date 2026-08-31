// SPDX-License-Identifier: SEE LICENSE IN LICENSE
pragma solidity ^0.8.24;

import {IERC20, SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

import "./BaseErrors.sol";
import {IUniswapV2Pair} from "./interfaces/IUniswapV2Pair.sol";
import {IUniswapV2Callee} from "./interfaces/IUniswapV2Callee.sol";
import {IUniswapV2Factory} from "./interfaces/IUniswapV2Factory.sol";
import {UniswapV2Token} from "./UniswapV2Token.sol";

contract UniswapV2Pair is IUniswapV2Pair {
    using SafeERC20 for IERC20;

    uint256 public constant MINIMUM_LIQUIDITY = 1000;
    address private immutable i_factory;
    UniswapV2Token private immutable i_uv2Token;

    uint112 private s_reserve0;
    uint112 private s_reserve1;
    uint32 private s_blockTimestampLast;
    // 1: unlock 2: locked
    // avoid use 0 to gas saving
    uint8 private s_lock = 1;
    // core: each pair contract have two tokens that are used to swap with each other
    address public s_token0;
    address public s_token1;
    // reserve0 * reserve1, as of immediately after the most recent liquidity event
    uint256 private s_kLast;

    event Swap(
        address indexed sender,
        uint256 amount0In,
        uint256 amount1In,
        uint256 amount0Out,
        uint256 amount1Out,
        address indexed to
    );
    event Mint(address indexed sender, uint256 amount0, uint256 amount1);

    modifier lock() {
        if (s_lock == 2) revert Locked();
        s_lock = 2;
        _;
        s_lock = 1;
    }

    constructor(address uv2Token) {
        i_factory = msg.sender;
        i_uv2Token = UniswapV2Token(uv2Token);
    }

    // -------------------- external -------------------- //
    function initialize(address token0, address token1) external override {
        if (msg.sender != i_factory) revert Forbidden();
        s_token0 = token0;
        s_token1 = token1;
    }

    function mint(address to) external override lock returns (uint256 liquidity) {
        (uint112 reserve0, uint112 reserve1,) = getReserves();
        uint256 balance0 = IERC20(s_token0).balanceOf(address(this));
        uint256 balance1 = IERC20(s_token1).balanceOf(address(this));
        uint256 amount0 = balance0 - reserve0;
        uint256 amount1 = balance1 - reserve1;

        bool feeOn = _mintFee(reserve0, reserve1); // this maybe change the totalSupply
        uint256 totalSupply = i_uv2Token.totalSupply();
        if (totalSupply == 0) {
            // x * y = L^2 => L = sqrt(x * y), sub MINIMUM_LIQUIDITY for protect against vault inflation attack
            liquidity = Math.sqrt(amount0 * amount1) - MINIMUM_LIQUIDITY;
            // permanently lock the first MINIMUM_LIQUIDITY tokens
            i_uv2Token.mint(address(0), MINIMUM_LIQUIDITY);
        } else {
            // s = dx * T / x0 = dy * T / y0
            liquidity = Math.min(amount0 * totalSupply / reserve0, amount1 * totalSupply / reserve1);
        }
        if (liquidity == 0) revert InsufficientLiquidity();
        i_uv2Token.mint(to, liquidity);

        _update(balance0, balance1, reserve0, reserve1);
        if (feeOn) s_kLast = uint256(reserve0) * reserve1; // previous steps updated r0 and r1
        emit Mint(msg.sender, amount0, amount1);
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
    // if fee is on, mint liquidity equivalent to 1/6th of the growth in sqrt(k)
    function _mintFee(uint112 reserve0, uint112 reserve1) private returns (bool feeOn) {
        address feeTo = IUniswapV2Factory(i_factory).getFeeTo();
        feeOn = feeTo != address(0);
        uint256 kLast = s_kLast;
        if (feeOn) {
            if (kLast > 0) {
                // x * y = k = L^2, L = sqrt(x0 * y0)
                uint256 rootK = Math.sqrt(uint256(reserve0) * reserve1);
                uint256 rootKLast = Math.sqrt(kLast);
                if (rootK > rootKLast) {
                    // (T * (L1 - L0)) / (L1 * 5 + L0) ???
                    uint256 numerator = i_uv2Token.totalSupply() * (rootK - rootKLast);
                    uint256 denominator = rootK * 5 + rootKLast;
                    uint256 liquidity = numerator / denominator;
                    if (liquidity > 0) i_uv2Token.mint(feeTo, liquidity);
                }
            }
        } else if (kLast > 0) {
            s_kLast = 0;
        }
    }

    function _update(uint256 balance0, uint256 balance1, uint112 reserve0, uint112 reserve1) private {
        // TODO
    }
}
