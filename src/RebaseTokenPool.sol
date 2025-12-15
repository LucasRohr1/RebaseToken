// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import {TokenPool} from "ccip/ccip/pools/TokenPool.sol";
import {Pool} from "ccip/ccip/libraries/Pool.sol";
import {IBurnMintERC20} from "ccip/ccip/interfaces/IBurnMintERC20.sol";
import {IRebaseToken} from "./interfaces/IRebaseToken.sol";

contract RebaseTokenPool is TokenPool
{
    constructor(IBurnMintERC20 token, address[] memory allowlist, address rmnProxy, address router) 
    TokenPool(token, 18, allowlist, rmnProxy, router) 
    {}

    function lockOrBurn(Pool.LockOrBurnInV1 calldata lockOrBurnIn) 
        external 
        override 
        returns (Pool.LockOrBurnOutV1 memory) 
        {
            _validateLockOrBurn(lockOrBurnIn);
            address originalSender = abi.decode(lockOrBurnIn.originalSender, (address));
            uint256 userInterestRate = IRebaseToken(address(i_token)).getUserInterestRate(originalSender);
            IRebaseToken(address(i_token)).burn(address(this), lockOrBurnIn.amount);

            return Pool.LockOrBurnOutV1({
                destTokenAddress: getRemoteToken(lockOrBurnIn.remoteChainSelector),
                destPoolData: abi.encode(userInterestRate)
            });
        }
        
    function releaseOrMint(Pool.ReleaseOrMintInV1 calldata releaseOrMintIn) 
        external 
        override 
        returns (Pool.ReleaseOrMintOutV1 memory) 
        {
            _validateReleaseOrMint(releaseOrMintIn);
            uint256 userInterestRate = abi.decode(releaseOrMintIn.sourcePoolData, (uint256));
            IRebaseToken(address(i_token)).mint(releaseOrMintIn.receiver, releaseOrMintIn.amount, userInterestRate);

            return Pool.ReleaseOrMintOutV1({
                destinationAmount: releaseOrMintIn.amount
            });
        }
}