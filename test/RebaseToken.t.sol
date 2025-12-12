// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import {Test, console} from "forge-std/Test.sol";
import {RebaseToken} from "../src/RebaseToken.sol";
import {IRebaseToken} from "../src/interfaces/IRebaseToken.sol";
import {Vault} from "../src/Vault.sol";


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
}