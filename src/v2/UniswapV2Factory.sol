// SPDX-License-Identifier: SEE LICENSE IN LICENSE
pragma solidity ^0.8.24;

import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";

import "./BaseErrors.sol";
import {IUniswapV2Factory} from "./interfaces/IUniswapV2Factory.sol";
import {UniswapV2Library} from "./libraries/UniswapV2Library.sol";
import {IUniswapV2Pair, UniswapV2Pair} from "./UniswapV2Pair.sol";

contract UniswapV2Factory is IUniswapV2Factory {
    address private s_feeTo;
    // Similar to owner, used to as setter to s_feeTo, consider to use Ownable if have multiple function needs to limit
    address private s_feeToSetter;
    // below tow variables used to frontend call (need to adapt)
    // To gas saving, other contract should use the feature of CREATE2 to calculating the address of pair
    mapping(address token0 => mapping(address token1 => address pair)) private s_tokenPairs;
    address[] private s_pairs;

    event PairCreated(address indexed token0, address indexed token1, address pair);

    constructor(address feeToSetter) {
        s_feeToSetter = feeToSetter;
    }

    // -------------------- external -------------------- //
    function createPair(address token0, address token1) external override returns (address pair) {
        // caller should ensure token0 < token1
        if (s_tokenPairs[token0][token1] != address(0)) revert AddressExist();
        // consider to use safe get name and symbol in release environment, because these function is optional
        // this clone project will not to handle it
        string memory name = string.concat(IERC20Metadata(token0).name(), "-", IERC20Metadata(token1).name());
        string memory symbol = string.concat(IERC20Metadata(token0).symbol(), "-", IERC20Metadata(token1).symbol());

        bytes32 salt = keccak256(abi.encodePacked(token0, token1));
        // no constructor args, some sets will in initialize(), it's to ensure simplify to get pair address
        UniswapV2Pair uniswapV2Pair = new UniswapV2Pair{salt: salt}();
        uniswapV2Pair.initialize(name, symbol, token0, token1);
        pair = address(uniswapV2Pair);

        s_tokenPairs[token0][token1] = pair;
        s_pairs.push(pair);
        emit PairCreated(token0, token1, pair);
    }

    function setFeeTo(address feeTo) external override {
        if (msg.sender != s_feeToSetter) revert Forbidden();
        s_feeTo = feeTo;
    }

    function setFeeToSetter(address feeToSetter) external override {
        if (msg.sender != s_feeToSetter) revert Forbidden();
        s_feeToSetter = feeToSetter;
    }

    // -------------------- public -------------------- //
    function getFeeTo() public view override returns (address feeTo) {
        feeTo = s_feeTo;
    }

    function getFeeToSetter() public view override returns (address feeToSetter) {
        feeToSetter = s_feeToSetter;
    }

    // should ensure token0 < token1
    function getPair(address token0, address token1) public view override returns (address pair) {
        pair = s_tokenPairs[token0][token1];
    }
}
