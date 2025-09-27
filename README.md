# Cross-chain Rebase token 

1. A protocol that allows users to deposit ETH into a Vault and then they get rewarded with rebase token for the same amount they deposited 

2. Will create a Rebase token which has a balanceOf function dynamic to show the changing balance with time (SYSTEM HAS INTEREST)
    - Balance increase linearly with time.
    - As our balanceOf function will be showing the change in balance but in the same time we want to reduce the amount of gas used 
    - The function will be view function which means it wont perform any minting, burning or any other action except showing the balance in real time
    - what's new here is perform on action method we gonna use which means the user will always know his/her new balance...
    - But the minting, burning, trasnferring or bridging won't happen except when the user make an action
3. Interest rate:
    - individually set an interest rate for each user base on a global interest rate of the protocol in the same time the user deposits to the vault.
    - The interest rate can only decrease by time to incentivise/reward early adopters.
    - This will increase token adoption.
# Rebase-Token
