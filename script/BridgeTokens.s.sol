// SPDX-License-Identifier: MIT

pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {IRouterClient} from "../lib/ccip/contracts/src/v0.8/ccip/interfaces/IRouterClient.sol";
import {Client} from "../lib/ccip/contracts/src/v0.8/ccip/libraries/Client.sol";
import {IERC20} from
    "../lib/ccip/contracts/src/v0.8/vendor/openzeppelin-solidity/v4.8.3/contracts/interfaces/IERC20.sol";

// This is what this script says: "Hey CCIP Router, here’s a message with X tokens for Y address on chain Z. I’ll pay the fee in LINK — go deliver it."

contract BridgeTokensScript is Script {
    function run(
        address routerAddress,
        uint64 destinationChainSelector,
        address receiverAddress,
        address tokenToSendAddress,
        uint256 amountToSend,
        address linkTokenAddress
    ) public {
        // Needed by the EVM2AnyMessage struct:
        Client.EVMTokenAmount[] memory tokenAmounts = new Client.EVMTokenAmount[](1);
        tokenAmounts[0] = Client.EVMTokenAmount({token: tokenToSendAddress, amount: amountToSend});
        vm.startBroadcast();
        // Creating our message:
        Client.EVM2AnyMessage memory message = Client.EVM2AnyMessage({
            receiver: abi.encode(receiverAddress),
            data: "",
            tokenAmounts: tokenAmounts, // It is an array in Client contract struct so we created the tokenAmounts above
            feeToken: linkTokenAddress,
            extraArgs: Client._argsToBytes(Client.EVMExtraArgsV1({gasLimit: 0})) // gasLimit set to 0 means no gas limit is enforced, we dont need the gas limit as we r not sending any data and CCIP wont receive any, u can also use the V2 version which allows u to set the allowOutOfOrderExecution option
        });
        // Getting the fees: Asks the router: "How much LINK do I need to pay for this cross-chain message?"...
        uint256 getFee = IRouterClient(routerAddress).getFee(destinationChainSelector, message);
        // Do the approvals:
        IERC20(linkTokenAddress).approve(routerAddress, getFee); // Approving the router to spend the LINK tokens to pay for the message fee
        IERC20(tokenToSendAddress).approve(routerAddress, amountToSend); // Approving the router to spend the tokens we want to bridge
        // Sending the message:
        IRouterClient(routerAddress).ccipSend(destinationChainSelector, message);
        vm.stopBroadcast();
    }
}
