//SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

import {Test, console} from "forge-std/Test.sol";
import {RebaseToken} from "../src/RebaseToken.sol";
import {IRebaseToken} from "../src/interfaces/IRebaseToken.sol";
import {RebaseTokenPool} from "../src/RebaseTokenPool.sol";
import {Vault} from "../src/Vault.sol";
import {CCIPLocalSimulatorFork, Register} from "@chainlink/local/ccip/CCIPLocalSimulatorFork.sol";
import {RegistryModuleOwnerCustom} from "@chainlink/local/ccip/tokenAdminRegistry/RegistryModuleOwnerCustom.sol";

import {TokenAdminRegistry} from "@chainlink/local/ccip/tokenAdminRegistry/TokenAdminRegistry.sol";

contract CrossChain is Test
{
    uint256 sepoliaFork;
    uint256 arbSepoliaFork;
    CCIPLocalSimulatorFork ccipLocalSimulatorFork;
    address constant owner = makeAddr("owner");

    RebaseToken sepoliaRebaseToken;
    RebaseToken arbSepoliaRebaseToken;

    Vault sepoliaVault;

    RebaseTokenPool sepoliaRebaseTokenPool;
    RebaseTokenPool arbSepoliaRebaseTokenPool;

    Register.NetworkDetails sepoliaNetworkDetails;
    Register.NetworkDetails arbSepoliaNetworkDetails;

    function setUp() public
    {
        sepoliaFork = vm.createSelectFork("sepolia-eth");
        arbSepoliaFork = vm.createFork("arb-sepolia");

        ccipLocalSimulatorFork = new CCIPLocalSimulatorFork();
        vm.makePersistent(address(ccipLocalSimulatorFork));

        // Deploy and configure on Ethereum Sepolia
        sepoliaNetworkDetails = ccipLocalSimulatorFork.getNetworkDetails(block.chainid);
        vm.startPrank(owner);
        sepoliaRebaseToken = new RebaseToken();
        sepoliaVault = new Vault(IRebaseToken(address(sepoliaRebaseToken)));
        sepoliaRebaseTokenPool = new RebaseTokenPool(
            sepoliaRebaseToken, 
            new address[](0), 
            sepoliaNetworkDetails.rmnProxyAddress, 
            sepoliaNetworkDetails.routerAddress
        );
        sepoliaRebaseToken.grantMintAndBurnRole(address(sepoliaVault));
        sepoliaRebaseToken.grantMintAndBurnRole(address(sepoliaRebaseTokenPool));
        RegistryModuleOwnerCustom(sepoliaNetworkDetails.registryModuleOwnerCustomAddress)
            .registerAdminViaGetCCIPAdmin(address(sepoliaRebaseToken));
        vm.stopPrank();

        // Deploy and configure on Arbitrum Sepolia
        vm.selectFork(arbSepoliaFork);
        arbSepoliaNetworkDetails = ccipLocalSimulatorFork.getNetworkDetails(block.chainid);
        arbSepoliaRebaseToken = new RebaseToken();
        arbSepoliaRebaseTokenPool = new RebaseTokenPool(
            arbSepoliaRebaseToken, 
            new address[](0), 
            arbSepoliaNetworkDetails.rmnProxyAddress, 
            arbSepoliaNetworkDetails.routerAddress
        );
        arbSepoliaRebaseToken.grantMintAndBurnRole(address(arbSepoliaRebaseTokenPool));
        RegistryModuleOwnerCustom(arbSepoliaNetworkDetails.registryModuleOwnerCustomAddress).
            address(arbSepoliaRebaseToken);
        vm.startPrank(owner);
        vm.stopPrank();


    }
}