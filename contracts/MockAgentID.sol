// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice Test double for the SPACE ID Agent ID registry: lets tests decide
///         which addresses "hold" an Agent ID via a settable balanceOf.
contract MockAgentID {
    mapping(address => uint256) private _balances;

    function setBalance(address account, uint256 value) external {
        _balances[account] = value;
    }

    function balanceOf(address account) external view returns (uint256) {
        return _balances[account];
    }
}
