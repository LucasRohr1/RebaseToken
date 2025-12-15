//SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import {Test, console} from "forge-std/Test.sol";
import {RebaseToken} from "../src/RebaseToken.sol";
import {IRebaseToken} from "../src/interfaces/IRebaseToken.sol";
import {RebaseTokenPool} from "../src/RebaseTokenPool.sol";
import {Vault} from "../src/Vault.sol";

contract CrossChain is Test
{
    RebaseToken private rebaseToken;
    RebaseTokenPool private rebaseTokenPool;
    Vault private vault;

    function setUp() public
    {
        rebaseToken = new RebaseToken();
        rebaseTokenPool = new RebaseTokenPool(IRebaseToken(address(rebaseToken)), [address(this)], address(0), address(0));
        vault = new Vault(IRebaseToken(address(rebaseToken)));
    }
}