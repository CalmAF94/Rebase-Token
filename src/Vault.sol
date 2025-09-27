// SPDX-License-Identifier: MIT

// 1️⃣ Pragma statements
// 2️⃣ Import statements
// 3️⃣ Errors
// 4️⃣ Interfaces
// 5️⃣ Libraries
// 6️⃣ Contract declaration
// 🅰 Types (structs, enums)
// 🅱 State variables
// 🅲 Events
// 🅳 Modifiers
// 🅴 Functions
// E1. Constructor
// E2. Receive & Fallback
// E3. External functions
// E4. Public functions
// E5. Internal functions
// E6. Private functions

pragma solidity ^0.8.24;

import {IRebaseToken} from "./Interfaces/IRebaseToken.sol";

// Vault is like a bank for users to deposit ETH and get RebaseTokens in return.
// this receives the ETH through the fallback function receive().
// The deposit function gets the interest rate, mints the amount of tokens (msg.value) to the user (msg.sender) while minding the interest rate.
// The redeem function burns the amount of tokens equal to the amount the user needs in ETH (will burn the whole balance with no dust remaining if the user asked for this), then it sends the amount of ETH to the user using .call which is better than .transfer as it returns a boolean to check if the transfer was successful or not, finally if it reverts it throws a custome error and if successful it emits an event.

////////////////////////
//////// Errors ///////
//////////////////////
error Vault__RedeemFailed();

contract Vault {
    // In this contract we need to pass an address to the constructor to:
    // 1. Create a deposit function that allows the user to deposit ETH and mints tokens to the user equal to the amount of ETH deposited.
    // 2. Create a redeem function that burns the tokens of the user and sends them back ETH.
    // 3. Create a way to add rewards to the vault.

    ////////////////////////
    /// State Variables ///
    //////////////////////

    IRebaseToken private immutable i_rebaseToken; // METHOD 2: 1) Make IRebaseToken a type ... Here the type was an address

    ////////////////////////
    ///////Events//////////
    //////////////////////
    event Deposit(address indexed user, uint256 amount);
    event Redeem(address indexed user, uint256 amount);

    // Method 2: 2) Add the type to the constructor parameter
    constructor(IRebaseToken _rebaseToken) {
        i_rebaseToken = _rebaseToken;
    }

    // Fallback function to receive ETH
    receive() external payable {}

    /**
     * @notice Allows users to deposit ETH into the vault and mints an equivalent amount of rebase tokens.
     */
    function deposit() external payable {
        uint256 interestRate = i_rebaseToken.getInterestRate(); // Reading the user’s current interest rate to pass it to the mint function.
        // We need to use the amount of ETH the user sent to mint tokens
        // IRebaseToken(i_rebaseToken).mint(msg.sender, msg.value); // alongside importing the interface this is METHOD 1
        i_rebaseToken.mint(msg.sender, msg.value, interestRate); // METHOD 2: 3) No need to identify it here, ... THIS IS A BETTER PRACTICE
        // msg.value to get the amount the user actually deposited.
        emit Deposit(msg.sender, msg.value);
    }

    /**
     * @notice Allows users to redeem their rebase tokens for ETH.
     * @param _amount THe amount of rebase tokens to redeem for ETH.
     */
    function redeem(uint256 _amount) external {
        if (_amount == type(uint256).max) {
            // Passing uint256.max is like saying “don’t bother calculating, just burn it all” ---> Avoiding any dust.
            _amount = i_rebaseToken.balanceOf(msg.sender);
        }
        // 1. We need to burn the amount of tokens the user wants to redeem:
        i_rebaseToken.burn(msg.sender, _amount);
        // 2. We need to send the user back the amount of ETH equal to the amount of burned tokens:
        // payable(msg.sender).transfer(_amount); METHOD 1 which isn't the best practice
        (bool success,) = payable(msg.sender).call{value: _amount}(""); // METHOD 2: This is a better practice
        // METHOD 2 let us make sure the transfer was successful as it returns a boolean.
        if (!success) {
            revert Vault__RedeemFailed();
        }
        emit Redeem(msg.sender, _amount);
    }

    /////////////////////////
    /// Getter functions ///
    ///////////////////////

    /**
     * @notice Gets the address of the rebase token contract.
     * @return The address of the rebase token contract.
     */
    function getRebaseTokenAddress() external view returns (address) {
        return address(i_rebaseToken);
    }
}
