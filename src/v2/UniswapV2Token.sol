// SPDX-License-Identifier: SEE LICENSE IN LICENSE
pragma solidity ^0.8.24;

import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract UniswapV2Token is IERC20Metadata, Ownable {
    uint256 private s_totalSupply;
    mapping(address => uint256) private s_balance;

    constructor(address owner) Ownable(owner) {}

    function name() external pure override returns (string memory) {
        return "UniswapV2Token";
    }

    function symbol() external pure override returns (string memory) {
        return "UV2";
    }

    function decimals() external pure override returns (uint8) {
        return 18;
    }

    function totalSupply() external view override returns (uint256) {
        return s_totalSupply;
    }

    function balanceOf(address account) external view override returns (uint256) {
        return s_balance[account];
    }

    function transfer(address to, uint256 value) external override returns (bool) {
        // TODO
    }

    function allowance(address owner, address spender) external view override returns (uint256) {
        // TODO
    }

    function approve(address spender, uint256 value) external override returns (bool) {
        // TODO
    }

    function transferFrom(address from, address to, uint256 value) external override returns (bool) {
        // TODO
    }

    function mint(address to, uint256 value) public onlyOwner {
        s_totalSupply += value;
        unchecked {
            s_balance[to] += value;
        }
        emit Transfer(address(0), to, value);
    }
}
