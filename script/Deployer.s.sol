// SPDX-License-Identifier: MIT

pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {CCIPLocalSimulatorFork, Register} from "../lib/chainlink-local/src/ccip/CCIPLocalSimulatorFork.sol"; // To get the RMN Proxy and Router addresses
import {IERC20} from "@ccip/contracts/src/v0.8/vendor/openzeppelin-solidity/v4.8.3/contracts/token/ERC20/IERC20.sol";
import {RegistryModuleOwnerCustom} from
    "../lib/ccip/contracts/src/v0.8/ccip/tokenAdminRegistry/RegistryModuleOwnerCustom.sol";
import {TokenAdminRegistry} from "../lib/ccip/contracts/src/v0.8/ccip/tokenAdminRegistry/TokenAdminRegistry.sol";
import {RebaseToken} from "../src/RebaseToken.sol";
import {RebaseTokenPool} from "../src/RebaseTokenPool.sol";
import {Vault} from "../src/Vault.sol";
import {IRebaseToken} from "../src/Interfaces/IRebaseToken.sol"; // Imported this as vault takes in its constructor an IRebaseToken

// The reason we made the deployment on 2 contracts is that we want ppl to be only able to deposit in the vault on the source chain only but we need the pool and the token to be on both chains...
contract TokenAndPoolDeployer is Script {
    ////////////////////////////////////////////// BIG FAT NOTE ////////////////////////////////////////////////////
    // If u r wondering how would i know these steps u will find these on chainlink site ---> CCIP ---> guides ... this is how Ciara did it and nobody ever needs to remeber all of this :D
    function run() public returns (RebaseToken token, RebaseTokenPool pool) {
        CCIPLocalSimulatorFork ccipLocalSimulatorFork = new CCIPLocalSimulatorFork(); // Creating and deploying the fork simulator
        Register.NetworkDetails memory networkDetails = ccipLocalSimulatorFork.getNetworkDetails(block.chainid); // Getting the network details of the chain we currently working on... the rmn proxy address and the router address

        vm.startBroadcast();
        token = new RebaseToken();
        pool = new RebaseTokenPool(
            IERC20(address(token)), new address[](0), networkDetails.rmnProxyAddress, networkDetails.routerAddress
        );

        vm.stopBroadcast();
    }
}

contract setPermissions is Script {
    function grantRole(address token, address pool) public {
        vm.startBroadcast();
        IRebaseToken(token).grantMintAndBurnRole(address(pool)); // Granting the pool the mint and burn roles
        vm.stopBroadcast();
    }

    function setAdmin(address token, address pool) public {
        vm.startBroadcast();
        CCIPLocalSimulatorFork ccipLocalSimulatorFork = new CCIPLocalSimulatorFork(); // Creating and deploying the fork simulator
        Register.NetworkDetails memory networkDetails = ccipLocalSimulatorFork.getNetworkDetails(block.chainid); // Getting the network details of the chain we currently working on... the rmn proxy address and the router address
        //vm.startBroadcast();
        RegistryModuleOwnerCustom(networkDetails.registryModuleOwnerCustomAddress).registerAdminViaOwner(address(token)); // Here we r calling RegistryModuleOwnerCustom from networkDetails.registryModuleOwnerCustomAddress then we call registerAdminViaOwner so that who ever calls this contract will be the owner (Chainlink steps)
        TokenAdminRegistry(networkDetails.tokenAdminRegistryAddress).acceptAdminRole(address(token)); // To accept the admin role (Chainlink steps)
        TokenAdminRegistry(networkDetails.tokenAdminRegistryAddress).setPool(address(token), address(pool)); // Setting the pool (Chainlink steps)
        vm.stopBroadcast();
    }
}

contract VaultDeployer is Script {
    function run(address _rebaseToken) public returns (Vault vault) {
        // returns the Vault address in order to see it when calling grantAndMintRole function
        vm.startBroadcast();
        vault = new Vault(IRebaseToken(_rebaseToken));
        IRebaseToken(_rebaseToken).grantMintAndBurnRole(address(vault)); // To grant the mint and burn role to the vault
        vm.stopBroadcast();
    }
}
