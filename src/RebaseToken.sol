// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import {ERC20} from "openzeppelin-contracts/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "openzeppelin-contracts/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "openzeppelin-contracts/contracts/utils/ReentrancyGuard.sol";
import {AccessControl} from "openzeppelin-contracts/contracts/access/AccessControl.sol";


/**
 * @title Cross-chain Rebase Token
 * @author @Lucas Rohr
 * @notice This is a cross-chain rebase token that incentivises users to deposit into a vault
 * @notice The interest rate in the smart contract can only decrease
 * @notice Each user will have their own interest rate that is set to the global interest rate at the time of deposit
 */
contract RebaseToken is ERC20, Ownable, ReentrancyGuard, AccessControl
{
    error RebaseToken__InterestRateCanOnlyDecrease(uint256 _currentInterestRate, uint256 _newInterestRate);
 
    uint256 private s_interestRate = 5e10;
    mapping(address => uint256) private s_userInterestRate;
    mapping(address => uint256) private s_userLastUpdatedTimestamp;
    uint256 private constant PRECIOSION_FACTOR = 1e18;
    bytes32 private constant MINT_AND_BURN_ROLE = keccak256("MINT_AND_BURN_ROLE");

    event RebaseToken__InterestRateSet(uint256 _newInterestRate);

    constructor() ERC20("RebaseToken", "RBT") Ownable(msg.sender)
    {
        
    }

    function grantMintAndBurnRole(address _to) external onlyOwner
    {
        _grantRole(MINT_AND_BURN_ROLE, _to);
    }

    function setInterestRate(uint256 _newInterestRate) external onlyOwner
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
    function mint(address _to, uint256 _amount, uint256 _userInterestRate) external onlyRole(MINT_AND_BURN_ROLE)
    {
        _mintAccruedInterest(_to);
        s_userInterestRate[_to] = _userInterestRate;
        _mint(_to, _amount);
    }

    /**
     * @notice Burn the user tokens when they withdraw from the vault
     * @param _from The user to burn the tokens from
     * @param _amount The amount of tokens to burn
     */
    function burn(address _from, uint256 _amount) external onlyRole(MINT_AND_BURN_ROLE)
    {
        if(_amount == type(uint256).max)
        {
            _amount = balanceOf(_from);
        }
        _mintAccruedInterest(_from);
        _burn(_from, _amount);
    }

    function getUserInterestRate(address _user) external view returns (uint256)
    {
        return s_userInterestRate[_user];
    }

    /**
     * @notice Get the principle balance of a user. This is the number of tokens that have currently
     * @notice been minted to the user, not including any interest that has accrued since the last time 
     * @notice the user interacted with the protocol.
     * @param _user The user to get the principle balance for
     * @return The principle balance of the user
     */
    function getPrincipleBalanceOf(address _user) external view returns (uint256) {
        return super.balanceOf(_user);
    }

    function getInterestRate() external view returns (uint256)
    {
        return s_interestRate;
    }


    /**
     * @notice Calculate the balance for the user & the accumulated interest since the last update
     * @notice (principle balance) + some interest that has accrued
     * @param _user The user to calculate the balance for
     * @return The The balance of the user + the interest that has accumulated since the last update
     */
    function _calculateAccruedInterestForUser(address _user) internal view returns (uint256)
    {
       uint256 timeElapsed = block.timestamp - s_userLastUpdatedTimestamp[_user];
       uint256 linearInterest = PRECIOSION_FACTOR + (s_userInterestRate[_user] * timeElapsed);
       return linearInterest;
    }

    
    function balanceOf(address _user) public view override returns (uint256)
    {
        return super.balanceOf(_user) * _calculateAccruedInterestForUser(_user) / PRECIOSION_FACTOR;
    }

    /**
     * @notice Transfer the tokens from one user to another
     * @param _recipient The recipient of the tokens
     * @param _amount The amount of tokens to transfer
     * @return True if the transfer is successful
     */

    function transfer(address _recipient, uint256 _amount) public override returns (bool)
    {
        _mintAccruedInterest(msg.sender);
        _mintAccruedInterest(_recipient);

        if(_amount == type(uint256).max)
        {
            _amount = balanceOf(msg.sender);
        }
        if(balanceOf(_recipient) == 0)
        {
            s_userInterestRate[_recipient] = s_userInterestRate[msg.sender];
            s_userLastUpdatedTimestamp[_recipient] = block.timestamp;
        }

        return super.transfer(_recipient, _amount);
    }

    function transferFrom(address _from, address _recipient, uint256 _amount) public override returns (bool)
    {
        _mintAccruedInterest(_from);
        _mintAccruedInterest(_recipient);
        
        if(_amount == type(uint256).max)
        {
            _amount = balanceOf(_from);
        }
        if(balanceOf(_recipient) == 0)
        {
            s_userInterestRate[_recipient] = s_userInterestRate[_from];
            s_userLastUpdatedTimestamp[_recipient] = block.timestamp;
        }

        return super.transferFrom(_from, _recipient, _amount);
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
        s_userLastUpdatedTimestamp[_user] = block.timestamp;
        // (5) mint the interest accrued to the user
        _mint(_user, balanceIncrease);
    }
}