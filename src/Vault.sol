// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import {IRebaseToken} from "./interfaces/IRebaseToken.sol";
import {Ownable} from "openzeppelin-contracts/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "openzeppelin-contracts/contracts/utils/ReentrancyGuard.sol";

contract Vault is Ownable, ReentrancyGuard
{
    IRebaseToken private immutable i_rebaseToken;

    event Vault__Deposit(address indexed _user, uint256 _amount);
    event Vault__Redeem(address indexed _user, uint256 _amount);
    error Vault__RedeemFailed();
    
    constructor(IRebaseToken _rebaseToken) Ownable(msg.sender)
    {
        i_rebaseToken = _rebaseToken;
    }

    receive() external payable {}


    /**
    * @notice Users Deposit ETH into the vault and redeem rebase tokens
    */
    function deposit() external payable nonReentrant
    {
        uint256 interestRate = i_rebaseToken.getInterestRate();
        IRebaseToken(i_rebaseToken).mint(msg.sender, msg.value, interestRate);
        emit Vault__Deposit(msg.sender, msg.value);
    }


    /**
    * @notice Allows users to redeem rebase tokens for ETH
    * @param _amount The amount of rebase tokens to redeem
    */
    function redeem(uint256 _amount) external nonReentrant
    {
        if(_amount == type(uint256).max)
        {
            _amount = i_rebaseToken.balanceOf(msg.sender);
        }

        IRebaseToken(i_rebaseToken).burn(msg.sender, _amount);
        (bool success, ) = payable(msg.sender).call{value: _amount}("");
        if(!success)
        {
            revert Vault__RedeemFailed();
        }
        emit Vault__Redeem(msg.sender, _amount);

    }

    /**
    * @notice Get the address of the rebase token
    * @return The address of the rebase token
    */
    function getRebaseToken() external view returns (address)
    {
        return address(i_rebaseToken);
    }

}