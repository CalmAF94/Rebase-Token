// SPDX-License-Identifier: MIT

pragma solidity ^0.8.24;

import {Pool} from "@ccip/contracts/src/v0.8/ccip/libraries/Pool.sol";
import {TokenPool} from "@ccip/contracts/src/v0.8/ccip/pools/TokenPool.sol";
import {IERC20} from "@ccip/contracts/src/v0.8/vendor/openzeppelin-solidity/v4.8.3/contracts/token/ERC20/IERC20.sol"; // Didn't import it diectly from openzeppelin because of version mismatch, imported from ccip
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {IRebaseToken} from "./Interfaces/IRebaseToken.sol";

// This pool is to ensure that first no inflation occur using burn/lock and mint/release mechanism, it also ensures that the accrued interest rate of the sender remains intact after bridging.abi
// The first function firstly validates the request with the standards defined in TokenPool, then it reads the current interest rate then burns the amount of tokens u gonna send... it also returns the struct needed for bridging which gives this data: destination token addres and the encoded data of the user's interest rate.
// The second function literally does the opposite which after validating the request it decodes the user's interest rate and mints the amount to the receiver alongside passing the interest rate to keep their accrual behavior consistent on the destination chain.

contract RebaseTokenPool is TokenPool {
    constructor(IERC20 _token, address[] memory _allowlist, address _rmnProxy, address _router)
        TokenPool(_token, _allowlist, _rmnProxy, _router)
    {}
    // This function will be called when tokens are sent from this chain (Source chain) to another...

    function lockOrBurn(Pool.LockOrBurnInV1 calldata lockOrBurnIn)
        external
        virtual
        returns (Pool.LockOrBurnOutV1 memory lockOrBurnOut)
    {
        _validateLockOrBurn(lockOrBurnIn); // Checks before doing anything if:
        // 1. The token is supported or not.
        // 2. If the chains are cursed or not.
        // 3. If the sender in the allowlist or not.
        // 4. _onlyOnRamp: Checks whether remote chain selector is configured on this contract, and if the msg.sender is a permissioned onRamp for the given chain on the Router.

        uint256 userInterestRate = IRebaseToken(address(i_token)).getUserInterestRate(lockOrBurnIn.originalSender); // i_token is the bridgeable token that is managed by this pool(From TokenPool contract), We read the original sender's current interest rate here, so we can ship it to the destination chain and keep the user’s accrual behavior consistent after bridging.
        IRebaseToken(address(i_token)).burn(address(this), lockOrBurnIn.amount); // After the user trasnfered the amount to the pool the amount will be burned from it (this is why we used address(this)), this keeps the total supply intact as the same amount will be minted on the destination chain preventing any inflation.

        // Returns the struct lockOrBurnOut which contains the destination token address and the destination pool data (which is encoded here by bytes):
        lockOrBurnOut = Pool.LockOrBurnOutV1({
            destTokenAddress: getRemoteToken(lockOrBurnIn.remoteChainSelector), // getRemoteToken function is available from TokenPool contract
            destPoolData: abi.encode(userInterestRate) // Returns all needed data to the destination chain here was only the userInterestRate.
        });
    }
    // This function will be called when this chain is receiving tokens from another chain(Destination chain)...

    function releaseOrMint(Pool.ReleaseOrMintInV1 calldata releaseOrMintIn)
        external
        virtual
        returns (Pool.ReleaseOrMintOutV1 memory)
    {
        _validateReleaseOrMint(releaseOrMintIn); // Validation before any work
        uint256 userInterestRate = abi.decode(releaseOrMintIn.sourcePoolData, (uint256)); // Decoding the sourcePoolData to get the userInterestRate that was sent from the source chain.
        IRebaseToken(address(i_token)).mint(releaseOrMintIn.receiver, releaseOrMintIn.amount, userInterestRate); // Minting the amount to the receiver alongside passing the userInterestRate to keep their accrual behavior consistent.
        return Pool.ReleaseOrMintOutV1({destinationAmount: releaseOrMintIn.amount});
    }
}
