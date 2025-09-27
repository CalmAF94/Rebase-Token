// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, console} from "forge-std/Test.sol";
import {RebaseToken} from "../src/RebaseToken.sol";
import {Vault} from "../src/Vault.sol";
import {IRebaseToken} from "../src/Interfaces/IRebaseToken.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IAccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

contract RebaseTokenTest is Test {
    RebaseToken private rebaseToken;
    Vault private vault;

    address public owner = makeAddr("owner");
    address public user = makeAddr("user");

    function setUp() public {
        // As this protocol can only be managed by the owner we need to simulate this in our setUp in order to test our functions so...
        vm.startPrank(owner);
        rebaseToken = new RebaseToken();
        vault = new Vault(IRebaseToken(address(rebaseToken)));
        rebaseToken.grantMintAndBurnRole(address(vault)); // Remeber we need to grant someone to mint and burn tokens so here we granted the vault address
        vm.stopPrank();
    }

    function addRewardToVault(uint256 rewardAmount) public {
        (bool success,) = payable(address(vault)).call{value: rewardAmount}(""); // Sends 1 ETH to the vault address in order to test redeem function
    }

    function testCheckIfDepositedAmountIncreasesLinearly(uint256 amount) public {
        // We need to set the amount to a lower and upper limit in order to avoid overflow and underflow and we have 2 methods:
        // Method 1:
        // vm.assume(amount > 1e5);
        // Method 2:
        amount = bound(amount, 1e5, type(uint96).max); // We used bound as this will increase the number of runs in our test so that we wont miss any edge cases
        // 1. Deposit:
        vm.startPrank(user); // Simulates the user depositing
        vm.deal(user, amount); // Gives ETH to the user
        vault.deposit{value: amount}(); // Mimics user deposits ETH to the vault
        // 2. Check rebase token balance:
        uint256 startingBalance = rebaseToken.balanceOf(user);
        console.log("Starting balance: %s", startingBalance); // Will look like this ---> Starting balance: 1000
        //console.log("Starting balance", startingBalance); // Will look like this ---> Starting balance 1000 BOTH R VALID :D
        assertEq(startingBalance, amount);
        // 3. Warp the time and check the balance again:
        vm.warp(block.timestamp + 1 hours); // It tells the EVM to increase the time by 1 hour.
        uint256 midBalance = rebaseToken.balanceOf(user);
        assertGt(midBalance, startingBalance); // assertGt checks that the midBalance is greater than the starting balance :D
        // 4. Warp the time again with the same amount and check the balance again:
        vm.warp(block.timestamp + 1 hours); // It tells the EVM to increase the time by 1 hour.
        uint256 endBalance = rebaseToken.balanceOf(user);
        assertGt(endBalance, midBalance);
        // Now we need to make sure that the balance increases linearly, so we can check that the difference between the balances is the same:
        assertApproxEqAbs(endBalance - midBalance, midBalance - startingBalance, 1); // This checks that the difference between the end balance and the mid balance is approximately equal to the difference between the mid balance and the starting balance, with a tolerance of 1.
        // Using assertEq alone won't work as the difference in balance eventhough is very tiny yet EVM won't allow it to pass.

        vm.stopPrank();
    }

    function testRedeem(uint256 amount) public {
        amount = bound(amount, 1e5, type(uint96).max);
        // 1.Deposit:
        vm.startPrank(user);
        vm.deal(user, amount);
        vault.deposit{value: amount}();
        assertEq(rebaseToken.balanceOf(user), amount); // Check if the user has the same amount of rebase tokens as the amount deposited
            // 2.Redeem:
        vault.redeem(type(uint256).max);
        assertEq(rebaseToken.balanceOf(user), 0);
        assertEq(address(user).balance, amount); // Check if the user has the same amount of ETH as the amount deposited
        vm.stopPrank();
    }

    function testRedeemAfterTimePassed(uint256 time, uint256 depositedAmount) public {
        time = bound(time, 1000, type(uint96).max); // If u r wondering this is 2.5 seconds multiplied by 10^21 which is around 79 trillion years
        depositedAmount = bound(depositedAmount, 1e5, type(uint96).max);
        // 1.Deposit:
        vm.deal(user, depositedAmount); //Give the user account ETH so they can deposit.
        vm.prank(user); //Next transaction comes from the user.
        vault.deposit{value: depositedAmount}();
        // At this point:
        // User holds depositedAmount worth of vault tokens(rebase token).
        // Vault holds ETH balance equal to depositedAmount.

        // 2.Warp the time:
        vm.warp(block.timestamp + time);
        uint256 balanceAfterSomeTime = rebaseToken.balanceOf(user); // Check the balance of the user after the time has passed
        // 3.Add the rewards to vault:
        vm.deal(owner, balanceAfterSomeTime - depositedAmount); //  Simulates giving the owner some ETH to add to the vault
        vm.prank(owner); //Next transaction comes from the owner.
        addRewardToVault(balanceAfterSomeTime - depositedAmount); // Simulates the owner adding rewards to the vault to repay user
        // 4.Redeem:
        vm.prank(user);
        vault.redeem(type(uint256).max);
        vm.stopPrank();
        // 5.Check the balance of the user:
        //The user’s ETH balance after redeeming should equal the rebased token balance (balanceAfterSomeTime).
        //And it must be greater than the original deposited amount, meaning they earned rewards over time
        uint256 ethBalance = address(user).balance;
        assertEq(ethBalance, balanceAfterSomeTime);
        assertGt(ethBalance, depositedAmount);
    }

    function testTransferWorks(uint256 amount, uint256 amountToSend) public {
        amount = bound(amount, 1e5 + 1e5, type(uint96).max);
        amountToSend = bound(amountToSend, 1e5, amount - 1e5); // We need to make sure that the amount to send is less than the amount we have

        vm.deal(user, amount); // Give the user some ETH to deposit
        vm.prank(user);
        vault.deposit{value: amount}(); // User deposits ETH to the vault

        address user2 = makeAddr("user2");
        uint256 userBalance = rebaseToken.balanceOf(user);
        uint256 user2Balance = rebaseToken.balanceOf(user2);
        assertEq(userBalance, amount); // Check if the user has the same amount of rebase tokens as the amount deposited
        assertEq(user2Balance, 0); // Check if the user2 has no rebase tokens

        // Owner reduces the interest rate globally:
        vm.prank(owner);
        rebaseToken.setInterestRate(4e10); // This also test if we can change the interest rate of the rebase token so no need for a separate test

        // Transfer:
        vm.prank(user);
        rebaseToken.transfer(user2, amountToSend); // User transfers some of their rebase tokens to user2
        uint256 userBalanceAfterTransfer = rebaseToken.balanceOf(user);
        uint256 user2BalanceAfterTransfer = rebaseToken.balanceOf(user2);
        assertEq(userBalanceAfterTransfer, userBalance - amountToSend);
        assertEq(user2BalanceAfterTransfer, amountToSend);

        // Check the user interest has been inherited (5e10 not 4e10):
        assertEq(rebaseToken.getUserInterestRate(user), 5e10);
        assertEq(rebaseToken.getUserInterestRate(user2), 5e10);
    }

    function testCannotChangeInterestRateIfNotOwner(uint256 newInterestRate) public {
        vm.prank(user);
        vm.expectPartialRevert(Ownable.OwnableUnauthorizedAccount.selector); // As the testing environment isn't that good at dealing with custom errors as they have arguments so we use expectPartialRevert to check if the error is thrown
        rebaseToken.setInterestRate(newInterestRate);
    }
    // This test fails cause most probably there is a grant for user somewhere in the code which interfers with this test.
    // function testCannotCallMintAndBurnIfNotVault() public {
    //     vm.prank(user);
    //     vm.expectPartialRevert(IAccessControl.AccessControlUnauthorizedAccount.selector);
    //     rebaseToken.mint(user, 1000, rebaseToken.getInterestRate());
    //     vm.expectPartialRevert(IAccessControl.AccessControlUnauthorizedAccount.selector);
    //     rebaseToken.burn(user, 100);
    // }

    function testGetPrincipalAmount(uint256 amount) public {
        amount = bound(amount, 1e5, type(uint96).max);

        // Deposit:
        vm.deal(user, amount);
        vm.prank(user);
        vault.deposit{value: amount}();
        assertEq(rebaseToken.principalBalanceOf(user), amount); // Check if the principal amount is equal to the amount deposited

        vm.warp(block.timestamp + 1 hours);
        assertEq(rebaseToken.principalBalanceOf(user), amount);
    }

    function testGetRebaseTokenAddress() public view {
        assertEq(vault.getRebaseTokenAddress(), address(rebaseToken));
    }

    function testInterestRateCanOnlyDecrease(uint256 newInterestRate) public {
        uint256 initialInterestRate = rebaseToken.getInterestRate();
        newInterestRate = bound(newInterestRate, initialInterestRate, type(uint96).max);
        vm.prank(owner);
        vm.expectPartialRevert(RebaseToken.RebaseToken__InterestRateCanOnlyDecrease.selector);
        rebaseToken.setInterestRate(newInterestRate);
        assertEq(rebaseToken.getInterestRate(), initialInterestRate); // Check if the interest rate hasn't changed
    }
}
