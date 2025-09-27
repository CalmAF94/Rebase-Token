// // SPDX-License-Identifier: MIT

// pragma solidity ^0.8.24;

// import {Test, console} from "forge-std/Test.sol";
// import {RebaseToken} from "../src/RebaseToken.sol";
// import {RebaseTokenPool} from "../src/RebaseTokenPool.sol";
// import {Vault} from "../src/Vault.sol";
// import {IRebaseToken} from "../src/Interfaces/IRebaseToken.sol";
// // CCIPLocalSimulatorFork is a contract that simulates the functionality of CCIP in a local environment, it gives u the router address, rmnProxy address, link address and chain selector for the chains u r working on...
// import {CCIPLocalSimulatorFork, Register} from "../lib/chainlink-local/src/ccip/CCIPLocalSimulatorFork.sol"; // Register is to make the network details struct available
// import {IERC20} from "@ccip/contracts/src/v0.8/vendor/openzeppelin-solidity/v4.8.3/contracts/token/ERC20/IERC20.sol";
// import {RegistryModuleOwnerCustom} from "@ccip/contracts/src/v0.8/ccip/tokenAdminRegistry/RegistryModuleOwnerCustom.sol";
// import {TokenAdminRegistry} from "@ccip/contracts/src/v0.8/ccip/tokenAdminRegistry/TokenAdminRegistry.sol";
// import {TokenPool} from "@ccip/contracts/src/v0.8/ccip/pools/TokenPool.sol";
// import {RateLimiter} from "@ccip/contracts/src/v0.8/ccip/libraries/RateLimiter.sol";
// import {Client} from "@ccip/contracts/src/v0.8/ccip/libraries/Client.sol";
// import {IRouterClient} from "@ccip/contracts/src/v0.8/ccip/interfaces/IRouterClient.sol";

// contract CrossChainTest is Test {
//     address owner = makeAddr("owner");
//     address user = makeAddr("user");
//     uint256 SEND_VALUE = 1e5;
//     uint256 sepoliaFork;
//     uint256 arbSepoliaFork; // Arbitrum-Sepolia
//     CCIPLocalSimulatorFork ccipLocalSimulatorFork;
//     // Identifying the tokens to be used:
//     RebaseToken sepoliaToken;
//     RebaseToken arbSepoliaToken;
//     Vault vault;
//     RebaseTokenPool sepoliaPool;
//     RebaseTokenPool arbSepoliaPool;
//     Register.NetworkDetails sepoliaNetworkDetails; // This gets all the data we need such as rmnProxy, router and chain selector
//     Register.NetworkDetails arbSepoliaNetworkDetails; // This gets all the data we need such as rmnProxy, router and chain selector

//     function setUp() public {
//         // 1. Creating the forks
//         sepoliaFork = vm.createSelectFork("sepolia-eth"); // The main chain we r using and whats between the parentheses is the rpc for the chain u can find this in foundry.toml and got it from alchemy.
//         arbSepoliaFork = vm.createFork("arb-sepolia"); // The forked chain we need to test on
//         // 2. Deploying the ccipLocalSimulator Fork contract & making it persistant accross both chains, this contract simulates the functionality of CCIP
//         ccipLocalSimulatorFork = new CCIPLocalSimulatorFork(); // Creating the new contract here
//         vm.makePersistent(address(ccipLocalSimulatorFork)); // The way the same addres CCIPLocalSimulatorFork is available on both chains...
//         // a. Deploy & configure on sepolia
//         // 3. Getting the details of the network which has all the addresses we need to interact with CCIP
//         sepoliaNetworkDetails = ccipLocalSimulatorFork.getNetworkDetails(block.chainid); // To get the network details, this one takes block.chainid as an argument as we r selecting sepolia as a source chain
//         vm.startPrank(owner);
//         sepoliaToken = new RebaseToken(); // Deployment step
//         vault = new Vault(IRebaseToken(address(sepoliaToken))); // Takes one argument which is the address of the token u wanna add to the vault, this will only be on sepolia as we only want users to be able to deposit & redeem on the source chain

//         // 4. Setting the pool:
//         sepoliaPool = new RebaseTokenPool(
//             IERC20(address(sepoliaToken)),
//             new address[](0), // This tells foundry that anyone can add to this array which is the vault itself
//             sepoliaNetworkDetails.rmnProxyAddress,
//             sepoliaNetworkDetails.routerAddress
//         );
//         // 6. Granting the mint & burn role to the vault & pool: (Yes step 6 comes before step 5 as we need to do this before setting the pool in the registry)
//         sepoliaToken.grantMintAndBurnRole(address(vault));
//         sepoliaToken.grantMintAndBurnRole(address(sepoliaPool));
//         // 5.Claiming and accepting the admin role using the registry contract in chainlink's ccip lib:
//         RegistryModuleOwnerCustom(sepoliaNetworkDetails.registryModuleOwnerCustomAddress).registerAdminViaOwner(
//             address(sepoliaToken)
//         );
//         TokenAdminRegistry(sepoliaNetworkDetails.tokenAdminRegistryAddress).acceptAdminRole(address(sepoliaToken)); // Accepting the admin role
//         TokenAdminRegistry(sepoliaNetworkDetails.tokenAdminRegistryAddress).setPool(
//             address(sepoliaToken), address(sepoliaPool)
//         ); // setting the pool
//         vm.stopPrank();

//         // b. Deploy & configure on Arb-Sepolia
//         vm.selectFork(arbSepoliaFork); // As this is the destination chain at the beginning we only created the fork without selecting it...
//         vm.startPrank(owner);
//         arbSepoliaNetworkDetails = ccipLocalSimulatorFork.getNetworkDetails(block.chainid); // Here we used block.chainid as we selected the arb sepolia network in the line above
//         arbSepoliaToken = new RebaseToken(); // Deployment step

//         // 4. Setting the pool:
//         arbSepoliaPool = new RebaseTokenPool(
//             IERC20(address(arbSepoliaToken)),
//             new address[](0), // This tells foundry that anyone can add to this array which is the vault itself
//             arbSepoliaNetworkDetails.rmnProxyAddress,
//             arbSepoliaNetworkDetails.routerAddress
//         );
//         // 6. Granting the mint & burn role to the pool:
//         arbSepoliaToken.grantMintAndBurnRole(address(arbSepoliaPool));
//         // 5. Claiming and accepting the admin role using the registry contract in chainlink's ccip lib:
//         RegistryModuleOwnerCustom(arbSepoliaNetworkDetails.registryModuleOwnerCustomAddress).registerAdminViaOwner(
//             address(arbSepoliaToken)
//         );
//         TokenAdminRegistry(arbSepoliaNetworkDetails.tokenAdminRegistryAddress).acceptAdminRole(address(arbSepoliaToken)); // Accepting the admin role
//         TokenAdminRegistry(arbSepoliaNetworkDetails.tokenAdminRegistryAddress).setPool(
//             address(arbSepoliaToken), address(arbSepoliaPool)
//         ); // setting the pool
//         vm.stopPrank();

//         configureTokenPool(
//             sepoliaFork,
//             address(sepoliaPool),
//             arbSepoliaNetworkDetails.chainSelector,
//             address(arbSepoliaPool),
//             address(arbSepoliaToken)
//         ); // Configuring the sepolia pool to work with arb-sepolia

//         configureTokenPool(
//             arbSepoliaFork,
//             address(arbSepoliaPool),
//             sepoliaNetworkDetails.chainSelector,
//             address(sepoliaPool),
//             address(sepoliaToken)
//         ); // Configuring the arb-sepolia pool to work with sepolia
//     }

//     // This function is created to apply any updates on the chains we r working on it takes two arguments in its constructor one to remove any old chains we worked on and the other is to add the chains we gonna work on
//     // Anything referred to as local this means the source chain and anything referred to as remote means the destination chain...
//     function configureTokenPool(
//         uint256 fork,
//         address localPool,
//         uint64 remoteChainSelector,
//         address remotePool,
//         address remoteTokenAddress
//     ) public {
//         vm.selectFork(fork);
//         vm.prank(owner);
//         // as remotePoolAddress & remoteTokenAddress r in bytes they need to be encoded so...
//         //bytes[] memory remotePoolAddress = new bytes[](1);
//         //remotePoolAddress[0] = abi.encode(remotePool);
//         TokenPool.ChainUpdate[] memory chainsToAdd = new TokenPool.ChainUpdate[](1); // literally telling foundry we gonna add 1 element adding one chain
//         //     struct ChainUpdate {
//         // uint64 remoteChainSelector; // ──╮ Remote chain selector
//         // bool allowed; // ────────────────╯ Whether the chain should be enabled
//         // bytes remotePoolAddress; //        Address of the remote pool, ABI encoded in the case of a remote EVM chain.
//         // bytes remoteTokenAddress; //       Address of the remote token, ABI encoded in the case of a remote EVM chain.
//         // RateLimiter.Config outboundRateLimiterConfig; // Outbound rate limited config, meaning the rate limits for all of the onRamps for the given chain
//         // RateLimiter.Config inboundRateLimiterConfig; // Inbound rate limited config, meaning the rate limits for all of the offRamps for the given chain
//         //}
//         // Next we need to pass the arguments needed by the struct ChainUpdate
//         chainsToAdd[0] = TokenPool.ChainUpdate({
//             remoteChainSelector: remoteChainSelector,
//             remotePoolAddress: abi.encode(remotePool),
//             remoteTokenAddress: abi.encode(remoteTokenAddress),
//             allowed: true,
//             outboundRateLimiterConfig: RateLimiter.Config({isEnabled: false, capacity: 0, rate: 0}),
//             inboundRateLimiterConfig: RateLimiter.Config({isEnabled: false, capacity: 0, rate: 0})
//         });
//         uint64[] memory remoteChainSelectorsToRemove = new uint64[](0); // Added this just in case if we need to remove an old chain
//         TokenPool(localPool).applyChainUpdates(chainsToAdd);
//     }

// function bridgeTokens(
//     uint256 amountToBridge,
//     uint256 localFork,
//     uint256 remoteFork,
//     Register.NetworkDetails memory localNetworkDetails, // memory because this is a struct
//     Register.NetworkDetails memory remoteNetworkDetails, // memory because this is a struct
//     RebaseToken localToken,
//     RebaseToken remoteToken
// ) public {
//     vm.selectFork(localFork);
//     //  struct EVM2AnyMessage {
//     // bytes receiver; // abi.encode(receiver address) for dest EVM chains
//     // bytes data; // Data payload
//     // EVMTokenAmount[] tokenAmounts; // Token transfers
//     // address feeToken; // Address of feeToken. address(0) means you will send msg.value.
//     // bytes extraArgs; // Populate this with _argsToBytes(EVMExtraArgsV2)
//     //}

//     Client.EVMTokenAmount[] memory tokenAmounts = new Client.EVMTokenAmount[](1); // Creating an empty array with one slot to fill
//     tokenAmounts[0] = Client.EVMTokenAmount({token: address(localToken), amount: amountToBridge}); // Filling the slot with the token address and the amount
//     Client.EVM2AnyMessage memory message = Client.EVM2AnyMessage({
//         receiver: abi.encode(user), // Imagining the user is sending himself the tokens so he is the sender and the reciever
//         data: "", // No data to send
//         tokenAmounts: tokenAmounts,
//         feeToken: localNetworkDetails.linkAddress, // Paying with link, if we wanted to pay with native token we would put address(0)
//         extraArgs: Client._argsToBytes(Client.EVMExtraArgsV1({gasLimit: 100_000})) // Setting gas limit to 0 means we dont need any limit
//     });

//     // Now we need to get the fees:
//     uint256 fee = IRouterClient(localNetworkDetails.routerAddress).getFee(remoteNetworkDetails.chainSelector, message);
//     ccipLocalSimulatorFork.requestLinkFromFaucet(user, fee); // Similar to vm.deal but more complete and specified to LINK
//     vm.prank(user); // Used individual line prank as we have no LINK token so we r relying on a function in the ccipLocalSimulatorFork contract to give us some LINK if start/stop prank is used we will face an issue
//     IERC20(localNetworkDetails.linkAddress).approve(localNetworkDetails.routerAddress, fee); // Approving the router to spend the fee in LINK
//     // vm.prank(user);
//     // IERC20(address).approve(localNetworkDetails.routerAddress, fee); // Approving the router to spend the fee in LINK
//     vm.prank(user);
//     IERC20(address(localToken)).approve(localNetworkDetails.routerAddress, amountToBridge); // Approving the router to spend the amount to bridge in localTokens

//     vm.prank(user);
//     RebaseToken(localToken).approve(localNetworkDetails.routerAddress, amountToBridge); // Approving the router to spend the amount to bridge in localTokens
//     uint256 localBalanceBefore = localToken.balanceOf(user);
//     vm.prank(user);
//     IRouterClient(localNetworkDetails.routerAddress).ccipSend(remoteNetworkDetails.chainSelector, message); // Casting the routerAddress to IRouterClient to call ccipSend function which needs the chainSelector we gonna send to and the message as arguments
//     uint256 localBalanceAfter = localToken.balanceOf(user);
//     assertEq(localBalanceAfter, localBalanceBefore - amountToBridge); // Asserting that the amount was deducted from the user
//     uint256 localUserInterestRate = localToken.getUserInterestRate(user);

//     // Propagate the message across chain:
//     vm.selectFork(remoteFork);
//     vm.warp(block.timestamp + 20 minutes); // Normally it takes some time for the message to propagate so to avoid any issues let's wait 20 minutes first
//     uint256 remoteBalanceBefore = remoteToken.balanceOf(user);
//     ccipLocalSimulatorFork.switchChainAndRouteMessage(remoteFork); // This function switches the chain and routes the message to the destination chain
//     uint256 remoteBalanceAfter = remoteToken.balanceOf(user);
//     assertEq(remoteBalanceAfter, remoteBalanceBefore + amountToBridge);
//     uint256 remoteUserInterestRate = remoteToken.getUserInterestRate(user);
//     assertEq(remoteUserInterestRate, localUserInterestRate);
// }

// function testBridgeAllTokens() public {
//     vm.selectFork(sepoliaFork);
//     vm.deal(user, SEND_VALUE); // sending some eth by the user so that he can deposit to the vault
//     vm.prank(user);
//     Vault(payable(address(vault))).deposit{value: SEND_VALUE}(); // To make this payable we need to cast vault to an address which needs to be casted to the contract Vault
//     assertEq(sepoliaToken.balanceOf(user), SEND_VALUE); // No time has passed so the user should have the same amount of tokens as the eth he deposited
//     bridgeTokens(
//         SEND_VALUE,
//         sepoliaFork,
//         arbSepoliaFork,
//         sepoliaNetworkDetails,
//         arbSepoliaNetworkDetails,
//         sepoliaToken,
//         arbSepoliaToken
//     );
//     // Bridging back the tokens to sepolia:
//     vm.selectFork(arbSepoliaFork);
//     vm.warp(block.timestamp + 20 minutes);
//     bridgeTokens(
//         arbSepoliaToken.balanceOf(user),
//         arbSepoliaFork,
//         sepoliaFork,
//         arbSepoliaNetworkDetails,
//         sepoliaNetworkDetails,
//         arbSepoliaToken,
//         sepoliaToken
//     );
//     console.log("Sepolia Router:", sepoliaNetworkDetails.routerAddress);
//     console.log("Sepolia RMN:", sepoliaNetworkDetails.rmnProxyAddress);
//     console.log("Sepolia LINK:", sepoliaNetworkDetails.linkAddress);

//     console.log("Arb Router:", arbSepoliaNetworkDetails.routerAddress);
//     console.log("Arb RMN:", arbSepoliaNetworkDetails.rmnProxyAddress);
//     console.log("Arb LINK:", arbSepoliaNetworkDetails.linkAddress);
// }
// }
