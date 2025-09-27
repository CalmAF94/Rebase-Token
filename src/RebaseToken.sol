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

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

// CRYSTAL CLEAR: This contract is an ERC20 token but it can be transfered cross chain it also has an interest system unlike the normal ERC20 token...
// It inherits the functionality of ERC20, Ownable which allows only the owner to call certain functions and allow some roles to others using AccessControl.
// First function is grantMintAndBurnRole which gives the right to the owner to choose who can mint and burn the tokens.
// Second function is setting the user's interest rate, it can't be higher than the global as the interest rate can only decrease.
// Third function is minting which first sees if the user deposited any amount previously and is eligible for interest if so if so it mints the accrued interest then mints the new amount and updates the user interest rate to the new global one.
// The fourth function is burning the tokens in case the user wants to withdraw or bridge to another chain, it firstly mints any accrued interest amount then burns the specified amount.
// The sixth function is the principalBalanceOf returns the raw minted tokens the user deposited without any interest...
// The seventh function is the balanceOf function which calculates the user's balance after any accumilated interest was added to the principal balance.
// Both transfer & transferFrom functions follow the same logic but transfer is the function used to transfer the tokens directly while transferFrom is used when it is approved by the user for someone else to send the token on his/her behalf for example the Vault contract.
// Both functions first mint any accrued interest for both the sender and the recipient then if the recipient has no balance it sets their interest rate to the sender's interest rate then it calls the inherited transfer or transferFrom function from the ERC20 contract.

// The mintAccruedInterest function firstly gets the user's principal balance using the super keyword, then gets the current balance after any interest was added, calculates the increase by subtracting the new amount from the principal amount, updates thr user's last timestamp and finally mints the increase to the user...

/*
* @title RebaseToken
* @author Yasser Mohammed :D
* @notice its a cross-chain rebase token that incentivizes the user depositing to a vault and gain interest in rewards.
* @notice The interest rate can only decrease rewarding the early adopters more.
* @notice Each user will have his/her own interest rate depending on the global interest rate which changes by time.
*/
contract RebaseToken is ERC20, Ownable, AccessControl {
    /////////////////////////////
    ///////// Errors ///////////
    ///////////////////////////
    error RebaseToken__InterestRateCanOnlyDecrease();

    //////////////////////////
    //// State Variables ////
    ////////////////////////
    uint256 private constant PRECISION_FACTOR = 1e18;
    bytes32 private constant MINT_AND_BURN_ROLE = keccak256("MINT_AND_BURN_ROLE"); // Role for minting and burning tokens, can be used for access control if needed.
    uint256 private s_interestRate = (5 * PRECISION_FACTOR) / 1e8; //10^-8 = 1/10^8 // 5% interest rate in basis points (1e18 = 100%) // Interest rate set by the owner of the system
    mapping(address => uint256) private s_userInterestRate;
    mapping(address => uint256) private s_userLastUpdatedTimestamp;

    //////////////////////
    ////// Events ///////
    ////////////////////
    event InterestRateSet(uint256 newInterestRate);

    constructor() ERC20("Rebase Token", "RBR") Ownable(msg.sender) {}

    /**
     * @notice Grants the MINT_AND_BURN_ROLE to the specified account.
     * @param _account The address of the account to grant the role to.
     * @dev This function can only be called by the owner of the contract.
     */
    // THERE IS A FLOW WITH THIS PROTOCOL AS THE OWNER CAN GRANT THE MINT_AND_BURN_ROLE TO THEMSELVES AND MINT AS MUCH TOKENS AS THEY WANT.
    function grantMintAndBurnRole(address _account) external onlyOwner {
        _grantRole(MINT_AND_BURN_ROLE, _account); // _grantRole from AccessControl contract which returns a boolean true if granted and false if not.
    }

    /**
     * @notice Sets the interest rate of the user if the new interest rate is more than the interest rate set by the owner it will revert.
     * @param _newInterestRate The new interest rate to be set.
     * @dev The interest rate can only decrease.
     */
    function setInterestRate(uint256 _newInterestRate) external onlyOwner {
        // onlyOwner modifier ensures that only the owner can call this function, u can find it in the OpenZeppelin Ownable contract.
        if (_newInterestRate >= s_interestRate) {
            revert RebaseToken__InterestRateCanOnlyDecrease();
        }
        // The first if statement should pass the revert condition in order to update the interest rate, in other words the below interest rate is guranteed to be less as it already passed the previous if condition.
        s_interestRate = _newInterestRate;
        emit InterestRateSet(_newInterestRate);
    }

    /**
     * @notice Gets the principal balance of the user, which is the number of tokens that have been minted for the user without any interest accrued since the last time the user has interacted with the protocol.
     * @param _user The user to get the principal balance for.
     * @return The principal balance of the user.
     */
    function principalBalanceOf(address _user) external view returns (uint256) {
        return super.balanceOf(_user);
    }

    /**
     * @notice Mints the user's tokens after depositing to the vault.
     * @param _to The address of the user to mint tokens for.
     * @param _amount The amount of tokens to mint.
     */
    function mint(address _to, uint256 _amount, uint256 _userInterestRate) external onlyRole(MINT_AND_BURN_ROLE) {
        // onlyRole modifier ensures that only the account with the MINT_AND_BURN_ROLE can call this function, this is inherited from the OpenZeppelin AccessControl contract.
        _mintAccruedInterest(_to); // In case a user previously deposited and minted then wanted to add more tokens to the vault.
        s_userInterestRate[_to] = _userInterestRate; // at first it was set to the global interestRate but while we were setting the pool ciara asked what if the user bridging their tokens to another chain while already having some tokens there wouldnt this ruin their interest rate? so taking from the releaseOrMint function in the pool we used the userInterestRate.
        _mint(_to, _amount);
    }

    /**
     * @notice Burns the user's tokens after withdrawl from the vault or bridging across chains.
     * @param _from The address of the user to burn tokens for.
     * @param _amount The amount of tokens to burn.
     */
    function burn(address _from, uint256 _amount) external onlyRole(MINT_AND_BURN_ROLE) {
        _mintAccruedInterest(_from);
        _burn(_from, _amount);
    }

    /**
     * @notice Calculate the balance of the user including the interest rate accumulated since last time the user balance was updated.
     * principal balance + interest has accrued.
     * @param _user The address of the user to calculate the balance for.
     * @return The balance of the user including the interest rate accumulated since last time the user balance was updated.
     * @dev This function overrides the balanceOf function from the ERC20 contract.
     */
    function balanceOf(address _user) public view override returns (uint256) {
        // 1) gets the user's principal balance (Number of tokens that actually have been minted for the user)
        // 2) Multiplys the principal balance by the user's interest rate that has been accumilated since the last time the user balance was updated.
        return super.balanceOf(_user) * _calculateUserInterestRateAccumilatedSinceLastUpdate(_user) / PRECISION_FACTOR; // super tills sol to use balanceOf function from the inherited ERC20 contract and nothing else.
            // THIS IS LITERALLY EQUAL TO: the original amount of tokens deposited multiplied by the interest rate accumilated since given time has passed.
    }

    /**
     * @notice Transfers tokens from the sender to the recipient and mints accrued interest for both the sender and recipient.
     * @param _recipient The address of the recipient to transfer tokens to.
     * @param _amount The amount of tokens to transfer.
     * @return A boolean value indicating whether the transfer was successful.
     * @dev This function overrides the transfer function from the ERC20 contract.
     */
    function transfer(address _recipient, uint256 _amount) public override returns (bool) {
        _mintAccruedInterest(msg.sender); // Mint accrued interest for the sender before transferring.
        _mintAccruedInterest(_recipient); // Mint accrued interest for the recipient before transferring
        // Shortened for send my whole balance
        if (_amount == type(uint256).max) {
            _amount = balanceOf(msg.sender);
        }
        // Used to set the interest rate of the receiver to be equal to the sender's
        if (balanceOf(_recipient) == 0) {
            s_userInterestRate[_recipient] = s_userInterestRate[msg.sender]; // If the recipient has no balance, set their interest rate to the sender's interest rate.
        }
        return super.transfer(_recipient, _amount); // Call the inherited transfer function from the ERC20 contract.
    }

    /**
     * @notice Transfers tokens from the sender to the recipient and mints accrued interest for both the sender and recipient.
     * @param _sender The address of the sender to transfer tokens from.
     * @param _recipient The address of the recipient to transfer tokens to.
     * @param _amount The amount of tokens to transfer.
     * @return A boolean value indicating whether the transfer was successful.
     * @dev This function overrides the transferFrom function from the ERC20 contract.
     */
    function transferFrom(address _sender, address _recipient, uint256 _amount) public override returns (bool) {
        _mintAccruedInterest(_sender);
        _mintAccruedInterest(_recipient);
        if (_amount == type(uint256).max) {
            _amount = balanceOf(_sender);
        }
        if (balanceOf(_recipient) == 0) {
            s_userInterestRate[_recipient] = s_userInterestRate[_sender];
        }
        return super.transferFrom(_sender, _recipient, _amount);
    }

    /**
     * @notice calculates the interest rate accumulated for the user since the last time the user balance was updated.
     * @param _user The address of the user to calculate the interest rate for.
     * @return linearInterest The interest rate  accumulated for the user since the last time the user balance was updated.
     */
    function _calculateUserInterestRateAccumilatedSinceLastUpdate(address _user)
        internal
        view
        returns (uint256 linearInterest)
    {
        // 1. We need to calculate the time since the last update
        // 2. We need to calculate the amount of linear growth of the interest rate.
        // Let's say i deposited 10 tokens
        // Interest rate is 0.5 tokens per second
        // Time elapsed is 2 seconds
        // principal amount + (principal amount * interest rate * time elapsed) = 10 + (10 * 0.5 *2) ---> to make it easier u can divide by principal amount
        // principal amount * (1 + interest rate * time elapsed) = 10 * (1 + 0.5 * 2) = 10 * 2 = 20 tokens
        uint256 timeElapsed = block.timestamp - s_userLastUpdatedTimestamp[_user];
        linearInterest = (PRECISION_FACTOR + (s_userInterestRate[_user] * timeElapsed)); // this is multiplying the rate at which the balance increases multiplied by the time elapsed the precision factor here is 1e18 which is equal to 1 if we didnt use it we wont add the principal amount to the equation
    }

    /**
     * @notice Mints accrued interest for the user who recently interacted with the protocol (mint, transfer, burn, etc.).
     * @param _user The address of the user to mint interest for.
     * @dev This function calculates the interest accrued for the user based on their current balance and the interest rate, and mints the appropriate amount of tokens to the user's address.
     */
    function _mintAccruedInterest(address _user) internal {
        // (1) Find their current rebase token balance that have been minted for the user --> principal balance
        uint256 previousPrincipalBalance = super.balanceOf(_user); // From the inherited ERC20 contract.
        // (2) Calculate their current balance including any interest --> what will be returned from balanceOf function
        uint256 currentBalance = balanceOf(_user); // From this contract.
        // Calculate the number of tokens that need to be minted to the user --> (2) - (1)
        uint256 balanceIncrease = currentBalance - previousPrincipalBalance;
        // We will also set the user's last updated time stamp
        s_userLastUpdatedTimestamp[_user] = block.timestamp;
        // Call _mint to mint the tokens to the user.
        _mint(_user, balanceIncrease);
    }
    //////////////////////////////////
    ///External & getter functions///
    ////////////////////////////////

    /**
     * @notice Gets the current interest rate for the entire system.
     * @return The current interest rate.
     */
    function getInterestRate() external view returns (uint256) {
        return s_interestRate;
    }

    /**
     * @notice Gets the current interest rate for each user.
     * @param _user The address of the user.
     */
    function getUserInterestRate(address _user) external view returns (uint256) {
        return s_userInterestRate[_user];
    }

    function getMintAndBurnRole() external pure returns (bytes32) {
        return MINT_AND_BURN_ROLE;
    }
}
