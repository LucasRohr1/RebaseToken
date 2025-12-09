// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import {ERC20} from "openzeppelin-contracts/token/ERC20/ERC20.sol";


/**
 * @title Cross-chain Rebase Token
 * @author @Lucas Rohr
 * @notice This is a cross-chain rebase token that incentivises users to deposit into a vault
 * @notice The interest rate in the smart contract can only decrease
 * @notice Each will user will have their own interest rate that is set to the global interest rate at the time of deposit
 */
contract RebaseToken is ERC20 
{
    error RebaseToken__InterestRateCanOnlyDecrease(uint256 _currentInterestRate, uint256 _newInterestRate);
 
    uint256 private s_interestRate = 5e10
    mapping(address => uint256) private s_userInterestRate;
    mapping(address => uint256) private s_userLastUpdatedTimestamp;
    uint256 private constant PRECIOSION_FACTOR = 1e18;

    event RebaseToken__InterestRateSet(uint256 _newInterestRate)
    constructor() ERC20("RebaseToken", "RBT") 
    {
        
    }

    function setInterestRate(uint256 _newInterestRate) external 
    {
        if (_newInterestRate > s_interestRate) {
            revert RebaseToken__InterestRateCanOnlyDecrease(s_interestRate, _newInterestRate);
        }
        s_interestRate = _newInterestRate;
        emit RebaseToken__InterestRateSet(s_interestRate);

    }

    /**
     * @notice Mint the user tokens when they deposit into the vault
     * @param _to The user to mint the tokens to
     * @param _amount The amount of tokens to mint
     */
    function mint(address _to, uint256 _amount) external 
    {
        _mintAccruedInterest(_to);
        s_userInterestRate[_to] = s_interestRate;
        mint(_to, _amount);
    }

    /**
     * @notice Burn the user tokens when they withdraw from the vault
     * @param _from The user to burn the tokens from
     * @param _amount The amount of tokens to burn
     */
    function burn(address _from, uint256 _amount) external 
    {
        if(_amount == type(uint256).max)
        {
            _amount = balanceOf(_from);
        }
        _mintAccruedInterest(_from);
        burn(_from, _amount);
    }

    function getUserInterestRate(address _user) external view returns (uint256)
    {
        return s_userInterestRate[_user];
    }


    /**
     * @notice Calculate the balance for the user & the accumulated interest since the last update
     * @notice (principle balance) + some interest that has accrued
     * @param _user The user to calculate the balance for
     * @return The The balance of the user + the interest that has accumulated since the last update
     */
    function _calculateAccruedInterestForUser(address _user) internal view returns (uint256 linearInterest)
    {
       uint256 timeElapsed = block.timestamp - s_userLastUpdatedTimestamp[_user];
       uint256 linearInterest = PRECIOSION_FACTOR + (s_userInterestRate[_user] * timeElapsed);
    }

    
    function balanceOf(address _user) public view override returns (uint256)
    {
        return super.balanceOf(_user) * _calculateAccruedInterestForUser(_user) / PRECIOSION_FACTOR;
    }
    
    /**
     * @notice Mint the accrued interest to the user since the last time they interacted with the protocol 
     * @notice (e.g, burn, mint, transfer, etc)
     * @param _user The user to mint the accrued interest to
     */
    function _mintAccruedInterest(address _user) internal
    {
        // (1) find the current balance of rebase tokens that have been minted to the user => principal
        uint256 previousPrincipalBalance = super.balanceOf(_user);
        // (2) calculate the current balance including any interest => balanceOf()
        uint256 currentBalance = balanceOf(_user);
        // (3) step(1) - step(2) = how much did the balance increase since the last update
        uint256 balanceIncrease = (currentBalance - previousPrincipalBalance);
        // (4) set the user's last updated timestamp
        s_userLastUpdatedTimestamp[_to] = block.timestamp;
        // (5) mint the interest accrued to the user
        _mint(_user, balanceIncrease);
    }
}