// SPDX-License-Identifier: SEE LICENSE IN LICENSE
pragma solidity ^0.8.24;

interface IUniswapV2Factory {
    function createPair(address token0, address token1) external returns (address pair);
    function setFeeTo(address feeTo) external;
    function setFeeToSetter(address feeToSetter) external;
    function getFeeTo() external view returns (address feeTo);
    function getFeeToSetter() external view returns (address feeToSetter);
    function getPair(address token0, address token1) external view returns (address pair);
}
