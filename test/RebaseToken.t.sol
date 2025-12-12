// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import {Test, console} from "forge-std/Test.sol";
import {RebaseToken} from "../src/RebaseToken.sol";
import {IRebaseToken} from "../src/interfaces/IRebaseToken.sol";
import {Vault} from "../src/Vault.sol";
import {Ownable} from "openzeppelin-contracts/contracts/access/Ownable.sol";
import {IAccessControl} from "openzeppelin-contracts/contracts/access/IAccessControl.sol";


contract RebaseTokenTest is Test
{
    RebaseToken private rebaseToken;
    Vault private vault;

    address public USER = makeAddr("USER");
    address public OWNER = makeAddr("OWNER");
    uint256 public INITIAL_FUNDS = 1 ether;

    function setUp() public 
    {
        vm.startPrank(OWNER);
        rebaseToken = new RebaseToken();
        vault = new Vault(IRebaseToken(address(rebaseToken)));
        rebaseToken.grantMintAndBurnRole(address(vault));
        (bool success, ) = payable(address(vault)).call{value: 1 ether}("");
        vm.stopPrank();
    }

    function testDepositLinear(uint256 _depositAmount) public 
    {
        _depositAmount = bound(_depositAmount, 1e5, 100 ether); 
        vm.startPrank(USER);
        vm.deal(USER, _depositAmount);
        vault.deposit{value: _depositAmount}();

        uint256 startingBalance = rebaseToken.balanceOf(USER);
        console.log("Starting balance: ", startingBalance);
        assertEq(startingBalance, _depositAmount);

        vm.warp(block.timestamp + 1 hours);
        uint256 middleBalance = rebaseToken.balanceOf(USER);
        assertGt(middleBalance, startingBalance);

        vm.warp(block.timestamp + 1 hours);
        uint256 endBalance = rebaseToken.balanceOf(USER);
        assertGt(endBalance, middleBalance);

        assertApproxEqAbs(endBalance - middleBalance, middleBalance - startingBalance, 1e18);
    } 

    function testRedeemStraightAway(uint256 _redeemAmount) public 
    {
        _redeemAmount = bound(_redeemAmount, 1e5, 100 ether);
        vm.startPrank(USER);
        vm.deal(USER, _redeemAmount);
        vault.deposit{value: _redeemAmount}();
        assertEq(address(vault).balance, _redeemAmount);

        vault.redeem(type(uint256).max);

        assertEq(rebaseToken.balanceOf(USER), 0);
        assertEq(address(USER).balance, _redeemAmount);

        vm.stopPrank();
    }

    function testRedeemAfterTimePassed(uint256 depositAmount, uint256 time) public 
    {
        time = bound(time, 1000, 20000 days);
        depositAmount = bound(depositAmount, 1e5, 100 ether);
        
        // 1. deposit
        vm.deal(USER, depositAmount);
        vm.prank(USER);
        vault.deposit{value: depositAmount}();

        // 2. warp the time
        vm.warp(block.timestamp + time);
        uint256 balanceAfterSomeTime = rebaseToken.balanceOf(USER);
        
        // 2. (b) Add the rewrads to the vault
        vm.deal(OWNER, balanceAfterSomeTime - depositAmount);
        vm.prank(OWNER);
        addRewardsToVault(balanceAfterSomeTime - depositAmount);
        
        // 3. redeem
        vm.prank(USER);
        vault.redeem(type(uint256).max);

        uint256 ethBalance = address(USER).balance;

        assertEq(ethBalance, balanceAfterSomeTime);
        assertGt(ethBalance, depositAmount);
    }

    function addRewardsToVault(uint256 _amount) internal {
        (bool success, ) = payable(address(vault)).call{value: _amount}("");
        require(success, "Failed to add rewards to vault");
    }

    function testTransfer(uint256 amount, uint256 amountToSend) public 
    {
        amount = bound(amount, 1e5 + 1e5, type(uint96).max);
        amountToSend = bound(amountToSend, 1e5, amount - 1e5);
        
        address user2 = makeAddr("user2");
        
        vm.deal(USER, amount);
        vm.prank(USER);
        vault.deposit{value: amount}();
        
        vm.prank(USER);
        rebaseToken.transfer(user2, amountToSend);
        
        uint256 userBalanceAfterTransfer = rebaseToken.balanceOf(USER);
        uint256 user2BalanceAfterTransfer = rebaseToken.balanceOf(user2);
        
        assertEq(userBalanceAfterTransfer, amount - amountToSend);
        assertEq(user2BalanceAfterTransfer, amountToSend);
        
        // check the user interest rate has been inherited (5e10 not 4e10)
        assertEq(rebaseToken.getUserInterestRate(user2), 5e10);
    }

    function testCannotSetInterestRateIfNotOwner(uint256 newInterestRate) public 
    {
        vm.prank(USER);
        vm.expectRevert(
        abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, USER));
        rebaseToken.setInterestRate(newInterestRate);
    }

    function testCannotCallMintAndBurnIfNotOwner() public 
    {
        vm.prank(USER);
        vm.expectPartialRevert(bytes4(IAccessControl.AccessControlUnauthorizedAccount.selector));
        rebaseToken.mint(USER, 100);
        vm.expectPartialRevert(bytes4(IAccessControl.AccessControlUnauthorizedAccount.selector));
        rebaseToken.burn(USER, 100);
    }

    function testGetPrincipleAmount(uint256 amount) public 
    {
        amount = bound(amount, 1e5, type(uint96).max);
        vm.deal(USER, amount);
        vm.prank(USER);
        vault.deposit{value: amount}();
        assertEq(rebaseToken.getPrincipleBalanceOf(USER), amount);
        
        vm.warp(block.timestamp + 1 hours);
        assertEq(rebaseToken.getPrincipleBalanceOf(USER), amount);
    }
}