// SPDX-License-Identifier: SEE LICENSE IN LICENSE
pragma solidity ^0.8.24;

import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {IERC20Errors} from "@openzeppelin/contracts/interfaces/draft-IERC6093.sol";

// https://eips.ethereum.org/EIPS/eip-20
contract UniswapV2Token is IERC20Metadata, IERC20Errors {
    string public override name;
    string public override symbol;
    uint8 public override decimals = 18;
    uint256 public override totalSupply;
    mapping(address _owner => uint256 balance) public override balanceOf;
    mapping(address _owner => mapping(address _spender => uint256 remaining)) public override allowance;

    // constructor(string memory _name, string memory _symbol) {
    //     name = _name;
    //     symbol = _symbol;
    // }

    function transfer(address _to, uint256 _value) public override returns (bool success) {
        return _transfer(msg.sender, _to, _value);
    }

    function transferFrom(address _from, address _to, uint256 _value) public override returns (bool success) {
        uint256 _allowance = allowance[_from][msg.sender];
        if (_value > _allowance) revert ERC20InsufficientAllowance(msg.sender, _allowance, _value);
        unchecked {
            allowance[_from][msg.sender] = _allowance - _value;
        }
        return _transfer(_from, _to, _value);
    }

    function approve(address _spender, uint256 _value) public override returns (bool success) {
        // _value can greater than balance, _spender can withdraw multiple times,
        // and will revert if balance insufficient in transferFrom
        // overwrite allowance each called, not sum
        allowance[msg.sender][_spender] = _value;
        emit Approval(msg.sender, _spender, _value);
        return true;
    }

    // -------------------- internal -------------------- //
    function _transfer(address from, address to, uint256 value) internal returns (bool) {
        uint256 balance = balanceOf[from];
        if (value > balance) revert ERC20InsufficientBalance(from, balance, value);
        unchecked {
            balanceOf[from] = balance - value;
            // Not overflow, totalSupply is unchanged
            balanceOf[to] += value;
        }
        emit Transfer(from, to, value);
        return true;
    }

    // Allowed to mint to address(0)
    function _mint(address to, uint256 value) internal {
        totalSupply += value;
        unchecked {
            balanceOf[to] += value;
        }
        emit Transfer(address(0), to, value);
    }

    function _burn(address from, uint256 value) internal {
        uint256 balance = balanceOf[from];
        if (value > balance) revert ERC20InsufficientBalance(from, balance, value);
        unchecked {
            balanceOf[from] = balance - value;
            totalSupply -= value;
        }
        emit Transfer(from, address(0), value);
    }
}
