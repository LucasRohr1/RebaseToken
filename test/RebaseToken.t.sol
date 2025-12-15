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
        rebaseToken.mint(USER, 100, rebaseToken.getInterestRate());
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

    function testGetRebaseTokenAddress() public view 
    {
        assertEq(vault.getRebaseToken(), address(rebaseToken));
    }

    function testRedeemFailureWhenInsufficientFunds() public 
    {
        // 1. USER deposits 1 ETH
        vm.deal(USER, 2 ether);
        vm.prank(USER);
        vault.deposit{value: 2 ether}();
        
       vm.warp(block.timestamp + 1 hours);
       vm.prank(USER);
       vm.expectRevert(Vault.Vault__RedeemFailed.selector);
       vault.redeem(type(uint256).max);
       vm.stopPrank();
    }

    function testDepositEmitsEvent() public 
    {
        uint256 depositAmount = 5 ether;
        vm.deal(USER, depositAmount);
        
        vm.prank(USER);
        vm.expectEmit(true, true, false, true);
        emit Vault.Vault__Deposit(USER, depositAmount);
        vault.deposit{value: depositAmount}();
    }

    function testRedeemEmitsEvent() public 
    {
        uint256 depositAmount = 3 ether;
        vm.deal(USER, depositAmount);
        vm.prank(USER);
        vault.deposit{value: depositAmount}();
        
        vm.prank(USER);
        vm.expectEmit(true, true, false, true);
        emit Vault.Vault__Redeem(USER, depositAmount);
        vault.redeem(type(uint256).max);
    }

    function testRedeemWithExactAmount(uint256 depositAmount, uint256 redeemAmount) public 
    {
        depositAmount = bound(depositAmount, 1e5, 10 ether);
        redeemAmount = bound(redeemAmount, 1e4, depositAmount - 1e4);
        
        vm.deal(USER, depositAmount);
        vm.prank(USER);
        vault.deposit{value: depositAmount}();
        
        uint256 balanceBeforeRedeem = rebaseToken.balanceOf(USER);
        assertEq(balanceBeforeRedeem, depositAmount);
        
        // Redeem exact amount (not type(uint256).max)
        vm.prank(USER);
        vault.redeem(redeemAmount);
        
        uint256 balanceAfterRedeem = rebaseToken.balanceOf(USER);
        assertEq(balanceAfterRedeem, depositAmount - redeemAmount);
        assertEq(address(USER).balance, redeemAmount);
    }

    // ============ Critical RebaseToken Tests ============

    function testSetInterestRateDecreases() public 
    {
        uint256 newRate = 3e10; // Decrease from 5e10 to 3e10
        
        // Verify event emission
        vm.prank(OWNER);
        vm.expectEmit(true, false, false, true);
        emit RebaseToken.RebaseToken__InterestRateSet(newRate);
        rebaseToken.setInterestRate(newRate);
        
        // Verify new rate is stored
        assertEq(rebaseToken.getInterestRate(), newRate);
        
        // Existing user should keep old rate
        vm.deal(USER, 1 ether);
        vm.prank(USER);
        vault.deposit{value: 1 ether}();
        assertEq(rebaseToken.getUserInterestRate(USER), newRate);
    }

    function testCannotIncreaseInterestRate() public 
    {
        uint256 currentRate = rebaseToken.getInterestRate(); // 5e10
        uint256 higherRate = 6e10;
        
        vm.prank(OWNER);
        vm.expectRevert(
            abi.encodeWithSelector(
                RebaseToken.RebaseToken__InterestRateCanOnlyDecrease.selector,
                currentRate,
                higherRate
            )
        );
        rebaseToken.setInterestRate(higherRate);
        
        // Verify rate unchanged
        assertEq(rebaseToken.getInterestRate(), currentRate);
    }

    function testTransferFrom(uint256 amount, uint256 transferAmount) public 
    {
        amount = bound(amount, 1e5, type(uint96).max);
        transferAmount = bound(transferAmount, 1e4, amount - 1e4);
        
        address user2 = makeAddr("user2");
        address user3 = makeAddr("user3");
        
        // USER deposits and gets tokens
        vm.deal(USER, amount);
        vm.prank(USER);
        vault.deposit{value: amount}();
        
        // USER approves user2
        vm.prank(USER);
        rebaseToken.approve(user2, transferAmount);
        
        // user2 calls transferFrom
        vm.prank(user2);
        rebaseToken.transferFrom(USER, user3, transferAmount);
        
        // Verify balances
        assertEq(rebaseToken.balanceOf(USER), amount - transferAmount);
        assertEq(rebaseToken.balanceOf(user3), transferAmount);
        
        // Verify user3 inherited USER's interest rate
        assertEq(rebaseToken.getUserInterestRate(user3), 5e10);
        
        // Verify allowance decreased
        assertEq(rebaseToken.allowance(USER, user2), 0);
    }

    function testTransferFromWithMaxAmount() public 
    {
        uint256 amount = 1000 ether;
        address user2 = makeAddr("user2");
        address user3 = makeAddr("user3");
        
        // USER deposits
        vm.deal(USER, amount);
        vm.prank(USER);
        vault.deposit{value: amount}();
        
        // USER approves user2 for infinite
        vm.prank(USER);
        rebaseToken.approve(user2, type(uint256).max);
        
        uint256 userBalance = rebaseToken.balanceOf(USER);
        
        // user2 calls transferFrom with type(uint256).max
        vm.prank(user2);
        rebaseToken.transferFrom(USER, user3, type(uint256).max);
        
        // Verify entire balance transferred
        assertEq(rebaseToken.balanceOf(USER), 0);
        assertEq(rebaseToken.balanceOf(user3), userBalance);
    }

    function testBurnWithMaxAmount() public 
    {
        uint256 amount = 5 ether;
        
        // USER deposits
        vm.deal(USER, amount);
        vm.prank(USER);
        vault.deposit{value: amount}();
        
        // Time passes, tokens grow
        vm.warp(block.timestamp + 10 hours);
        
        uint256 balanceWithInterest = rebaseToken.balanceOf(USER);
        assertGt(balanceWithInterest, amount); // Should have grown
        
        // Add rewards to vault for redemption
        vm.deal(OWNER, balanceWithInterest - amount);
        vm.prank(OWNER);
        addRewardsToVault(balanceWithInterest - amount);
        
        // Vault burns with type(uint256).max
        vm.prank(USER);
        vault.redeem(type(uint256).max);
        
        // Verify entire balance burned
        assertEq(rebaseToken.balanceOf(USER), 0);
    }

    function testTransferToExistingHolder() public 
    {
        uint256 amount1 = 10 ether;
        uint256 amount2 = 5 ether;
        address user2 = makeAddr("user2");
        
        // USER and user2 both deposit at time T0 with rate 5e10
        vm.deal(USER, amount1);
        vm.prank(USER);
        vault.deposit{value: amount1}();
        
        vm.deal(user2, amount2);
        vm.prank(user2);
        vault.deposit{value: amount2}();
        
        // Both have rate 5e10
        assertEq(rebaseToken.getUserInterestRate(USER), 5e10);
        assertEq(rebaseToken.getUserInterestRate(user2), 5e10);
        
        // Owner decreases rate to 3e10
        vm.prank(OWNER);
        rebaseToken.setInterestRate(3e10);
        
        // USER transfers to user2 (who already has balance)
        vm.prank(USER);
        rebaseToken.transfer(user2, 1 ether);
        
        // user2 should KEEP their original rate (not inherit USER's rate)
        assertEq(rebaseToken.getUserInterestRate(user2), 5e10);
        
        // Both should still have their original rates
        assertEq(rebaseToken.getUserInterestRate(USER), 5e10);
    }

    // ============ Additional Branch Coverage Tests ============

    function testTransferWithMaxAmount() public 
    {
        uint256 amount = 10 ether;
        address user2 = makeAddr("user2");
        
        // USER deposits
        vm.deal(USER, amount);
        vm.prank(USER);
        vault.deposit{value: amount}();
        
        uint256 userBalance = rebaseToken.balanceOf(USER);
        
        // Transfer with type(uint256).max (branch at line 129-131)
        vm.prank(USER);
        rebaseToken.transfer(user2, type(uint256).max);
        
        // Verify entire balance transferred
        assertEq(rebaseToken.balanceOf(USER), 0);
        assertEq(rebaseToken.balanceOf(user2), userBalance);
    }

    function testTransferFromToExistingHolder() public 
    {
        uint256 amount1 = 8 ether;
        uint256 amount2 = 4 ether;
        address user2 = makeAddr("user2");
        address user3 = makeAddr("user3");
        
        // USER and user3 both deposit (both get rate 5e10)
        vm.deal(USER, amount1);
        vm.prank(USER);
        vault.deposit{value: amount1}();
        
        vm.deal(user3, amount2);
        vm.prank(user3);
        vault.deposit{value: amount2}();
        
        // Owner decreases rate
        vm.prank(OWNER);
        rebaseToken.setInterestRate(2e10);
        
        // USER approves user2
        vm.prank(USER);
        rebaseToken.approve(user2, 1 ether);
        
        // user2 transfers from USER to user3 (who already has balance)
        vm.prank(user2);
        rebaseToken.transferFrom(USER, user3, 1 ether);
        
        // user3 should KEEP their original rate (else branch at line 151)
        assertEq(rebaseToken.getUserInterestRate(user3), 5e10);
        assertEq(rebaseToken.getUserInterestRate(USER), 5e10);
    }

    function testBurnWithSpecificAmount() public 
    {
        uint256 amount = 10 ether;
        uint256 burnAmount = 3 ether;
        
        // USER deposits
        vm.deal(USER, amount);
        vm.prank(USER);
        vault.deposit{value: amount}();
        
        assertEq(rebaseToken.balanceOf(USER), amount);
        
        // Add rewards for partial withdrawal
        vm.deal(OWNER, burnAmount);
        vm.prank(OWNER);
        addRewardsToVault(burnAmount);
        
        // Redeem specific amount (not type(uint256).max) - else branch at line 68
        vm.prank(USER);
        vault.redeem(burnAmount);
        
        // Verify partial burn
        assertEq(rebaseToken.balanceOf(USER), amount - burnAmount);
        assertEq(address(USER).balance, burnAmount);
    }

    function testMultipleDepositsUpdateUserRate() public 
    {
        uint256 amount1 = 5 ether;
        uint256 amount2 = 3 ether;
        
        // First deposit with rate 5e10
        vm.deal(USER, amount1);
        vm.prank(USER);
        vault.deposit{value: amount1}();
        assertEq(rebaseToken.getUserInterestRate(USER), 5e10);
        
        // Owner decreases rate to 2e10
        vm.prank(OWNER);
        rebaseToken.setInterestRate(2e10);
        
        // Second deposit should update user's rate to 2e10 (line 57)
        vm.deal(USER, amount2);
        vm.prank(USER);
        vault.deposit{value: amount2}();
        
        // User rate should be updated to new global rate
        assertEq(rebaseToken.getUserInterestRate(USER), 2e10);
        assertEq(rebaseToken.balanceOf(USER), amount1 + amount2);
    }
}