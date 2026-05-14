// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title Splitter
 * @notice Safely split ETH/ETC payments among multiple recipients.
 * Designed for the tiny-bounties tutorial: splitting ETH and ETC 
 * after the DAO hard fork.
 */
contract Splitter {
    address public owner;
    uint256 public totalSplit;
    uint256 public emergencyWithdrawalDelay = 3 days;
    uint256 public emergencyRequestTime;
    
    struct Payee {
        address wallet;
        uint256 shareBps; // basis points (10000 = 100%)
    }
    
    Payee[] public payees;
    
    event Received(address indexed from, uint256 amount);
    event Split(address indexed to, uint256 amount);
    event PayeeAdded(address indexed wallet, uint256 shareBps);
    event PayeeRemoved(address indexed wallet);
    event EmergencyWithdrawalRequested(uint256 timestamp);
    event EmergencyWithdrawalExecuted(address indexed to, uint256 amount);
    
    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }
    
    modifier validPayees() {
        require(payees.length > 0, "No payees configured");
        _;
    }
    
    constructor(address[] memory _wallets, uint256[] memory _sharesBps) {
        require(_wallets.length == _sharesBps.length, "Arrays length mismatch");
        require(_wallets.length > 0, "At least one payee required");
        
        owner = msg.sender;
        
        uint256 totalShares;
        for (uint256 i = 0; i < _wallets.length; i++) {
            require(_wallets[i] != address(0), "Zero address not allowed");
            require(_sharesBps[i] > 0, "Share must be > 0");
            totalShares += _sharesBps[i];
            payees.push(Payee(_wallets[i], _sharesBps[i]));
            emit PayeeAdded(_wallets[i], _sharesBps[i]);
        }
        require(totalShares == 10000, "Shares must sum to 10000 bps (100%)");
    }
    
    /// @notice Receive ETH and auto-split
    receive() external payable {
        emit Received(msg.sender, msg.value);
        _split(msg.value);
    }
    
    /// @notice Fallback for any data calls with ETH
    fallback() external payable {
        emit Received(msg.sender, msg.value);
        _split(msg.value);
    }
    
    /// @notice Split a specific amount manually
    function split() external payable validPayees {
        require(msg.value > 0, "Must send ETH");
        emit Received(msg.sender, msg.value);
        _split(msg.value);
    }
    
    /// @notice Internal split logic
    function _split(uint256 amount) internal {
        uint256 distributed;
        
        for (uint256 i = 0; i < payees.length; i++) {
            uint256 share = (amount * payees[i].shareBps) / 10000;
            if (share > 0) {
                (bool success, ) = payees[i].wallet.call{value: share}("");
                require(success, "Transfer failed");
                distributed += share;
                emit Split(payees[i].wallet, share);
            }
        }
        
        totalSplit += distributed;
        
        // Handle rounding dust - stays in contract
        uint256 dust = amount - distributed;
        if (dust > 0 && payees.length > 0) {
            // Send dust to first payee
            (bool success, ) = payees[0].wallet.call{value: dust}("");
            require(success, "Dust transfer failed");
            totalSplit += dust;
        }
    }
    
    /// @notice Request emergency withdrawal (starts delay timer)
    function requestEmergencyWithdrawal() external onlyOwner {
        emergencyRequestTime = block.timestamp;
        emit EmergencyWithdrawalRequested(block.timestamp);
    }
    
    /// @notice Execute emergency withdrawal after delay
    function executeEmergencyWithdrawal() external onlyOwner {
        require(emergencyRequestTime > 0, "No pending request");
        require(
            block.timestamp >= emergencyRequestTime + emergencyWithdrawalDelay,
            "Delay not elapsed"
        );
        
        uint256 balance = address(this).balance;
        require(balance > 0, "No balance");
        
        emergencyRequestTime = 0;
        (bool success, ) = owner.call{value: balance}("");
        require(success, "Emergency transfer failed");
        
        emit EmergencyWithdrawalExecuted(owner, balance);
    }
    
    /// @notice Add a new payee (owner only)
    function addPayee(address _wallet, uint256 _shareBps) external onlyOwner {
        require(_wallet != address(0), "Zero address not allowed");
        require(_shareBps > 0, "Share must be > 0");
        
        // Verify total still sums to 10000
        uint256 total = _shareBps;
        for (uint256 i = 0; i < payees.length; i++) {
            total += payees[i].shareBps;
        }
        require(total == 10000, "Shares must sum to 10000");
        
        payees.push(Payee(_wallet, _shareBps));
        emit PayeeAdded(_wallet, _shareBps);
    }
    
    /// @notice Remove last payee and redistribute (owner only)
    function removeLastPayee() external onlyOwner {
        require(payees.length > 1, "Must keep at least one payee");
        
        Payee memory removed = payees[payees.length - 1];
        payees.pop();
        
        // Redistribute removed share proportionally
        uint256 redistributeBps = removed.shareBps;
        uint256 remainingTotal;
        for (uint256 i = 0; i < payees.length; i++) {
            remainingTotal += payees[i].shareBps;
        }
        
        for (uint256 i = 0; i < payees.length; i++) {
            uint256 extra = (redistributeBps * payees[i].shareBps) / remainingTotal;
            payees[i].shareBps += extra;
        }
        
        emit PayeeRemoved(removed.wallet);
    }
    
    /// @notice Get contract balance
    function getBalance() external view returns (uint256) {
        return address(this).balance;
    }
    
    /// @notice Get payee count
    function getPayeeCount() external view returns (uint256) {
        return payees.length;
    }
    
    /// @notice Get all payees
    function getAllPayees() external view returns (
        address[] memory wallets,
        uint256[] memory shares
    ) {
        wallets = new address[](payees.length);
        shares = new uint256[](payees.length);
        
        for (uint256 i = 0; i < payees.length; i++) {
            wallets[i] = payees[i].wallet;
            shares[i] = payees[i].shareBps;
        }
    }
}
