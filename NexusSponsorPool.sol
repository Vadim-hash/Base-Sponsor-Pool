// SPDX-License-Identifier: MIT
pragma solidity 0.8.37;

contract NexusSponsorPool {
    struct Campaign {
        address payable sponsor;
        uint256 budgetWei;
        uint256 maxRebateWei;
        bool isActive;
        bytes32 dappHash;
    }

    address payable public immutable poolAdmin;
    string public poolDescriptor;
    uint256 public platformFeeBps; // 200 = 2.0%
    uint256 public campaignCounter;
    uint256 public accumulatedFees;
    bool public isPoolHalted;

    mapping(address => bool) public approvedRelayers;
    mapping(uint256 => Campaign) public campaigns;

    event RelayerAdded(address indexed relayer);
    event CampaignCanceled(uint256 indexed campaignId, address indexed sponsor, uint256 refunded);
    event CampaignCreated(uint256 indexed campaignId, address indexed sponsor, uint256 budget, uint256 maxRebate);
    event TreasuryDeposited(address indexed funder, uint256 amount);
    event ReservesEmptied(address indexed admin, uint256 amount);
    event RebateExecuted(uint256 indexed campaignId, address indexed user, uint256 amount);
    event FeesGathered(address indexed admin, uint256 amount);
    event PoolHaltToggled(bool isHalted);
    event RelayerRevoked(address indexed relayer);
    event DescriptorUpdated(string newDescriptor);

    modifier onlyAdmin() {
        require(msg.sender == poolAdmin, "NexusSponsor: Access denied");
        _;
    }

    modifier whenNotHalted() {
        require(!isPoolHalted, "NexusSponsor: Pool is halted");
        _;
    }

    constructor() {
        poolAdmin = payable(msg.sender);
        poolDescriptor = "Nexus Base Gas Sponsor Pool v1";
        platformFeeBps = 200; // 2.0%
        isPoolHalted = false;
        approvedRelayers[msg.sender] = true;
    }

    // 1. addApprovedRelayer
    function addApprovedRelayer(address relayer) external onlyAdmin {
        require(!approvedRelayers[relayer], "NexusSponsor: Already approved");
        approvedRelayers[relayer] = true;
        emit RelayerAdded(relayer);
    }

    // 2. cancelSponsorCampaign
    function cancelSponsorCampaign(uint256 campaignId) external {
        Campaign storage c = campaigns[campaignId];
        require(campaignId > 0 && campaignId <= campaignCounter, "NexusSponsor: Invalid ID");
        require(c.isActive, "NexusSponsor: Already inactive");
        require(msg.sender == c.sponsor || msg.sender == poolAdmin, "NexusSponsor: Unauthorized");

        c.isActive = false;
        uint256 remaining = c.budgetWei;
        c.budgetWei = 0;

        if (remaining > 0) {
            (bool sent, ) = c.sponsor.call{value: remaining}("");
            require(sent, "NexusSponsor: Refund failed");
        }

        emit CampaignCanceled(campaignId, c.sponsor, remaining);
    }

    // 3. createSponsorCampaign
    function createSponsorCampaign(uint256 maxRebateWei, bytes32 dappHash) external payable whenNotHalted returns (uint256) {
        require(msg.value > 0, "NexusSponsor: Zero budget");
        require(maxRebateWei > 0 && maxRebateWei <= msg.value, "NexusSponsor: Invalid rebate cap");

        uint256 fee = (msg.value * platformFeeBps) / 10000;
        uint256 netBudget = msg.value - fee;
        accumulatedFees += fee;

        campaignCounter++;
        campaigns[campaignCounter] = Campaign({
            sponsor: payable(msg.sender),
            budgetWei: netBudget,
            maxRebateWei: maxRebateWei,
            isActive: true,
            dappHash: dappHash
        });

        emit CampaignCreated(campaignCounter, msg.sender, netBudget, maxRebateWei);
        return campaignCounter;
    }

    // 4. depositPoolTreasury
    function depositPoolTreasury() external payable whenNotHalted {
        require(msg.value > 0, "NexusSponsor: Zero deposit");
        accumulatedFees += msg.value;
        emit TreasuryDeposited(msg.sender, msg.value);
    }

    // 5. emptyPoolReserves
    function emptyPoolReserves() external onlyAdmin {
        uint256 balance = address(this).balance;
        require(balance > 0, "NexusSponsor: Zero balance");

        accumulatedFees = 0;
        (bool sent, ) = poolAdmin.call{value: balance}("");
        require(sent, "NexusSponsor: Sweep failed");

        emit ReservesEmptied(poolAdmin, balance);
    }

    // 6. executeSponsoredRebate
    function executeSponsoredRebate(uint256 campaignId, address payable user, uint256 rebateWei) external whenNotHalted {
        require(approvedRelayers[msg.sender], "NexusSponsor: Not a relayer");
        Campaign storage c = campaigns[campaignId];
        require(campaignId > 0 && campaignId <= campaignCounter, "NexusSponsor: Invalid ID");
        require(c.isActive, "NexusSponsor: Campaign inactive");
        require(rebateWei > 0 && rebateWei <= c.maxRebateWei, "NexusSponsor: Rebate exceeds cap");
        require(c.budgetWei >= rebateWei, "NexusSponsor: Insufficient budget");

        c.budgetWei -= rebateWei;
        if (c.budgetWei == 0) {
            c.isActive = false;
        }

        (bool sent, ) = user.call{value: rebateWei}("");
        require(sent, "NexusSponsor: Rebate transfer failed");

        emit RebateExecuted(campaignId, user, rebateWei);
    }

    // 7. gatherPlatformFees
    function gatherPlatformFees() external onlyAdmin {
        uint256 amount = accumulatedFees;
        require(amount > 0, "NexusSponsor: Zero fees");

        accumulatedFees = 0;
        (bool sent, ) = poolAdmin.call{value: amount}("");
        require(sent, "NexusSponsor: Harvest failed");

        emit FeesGathered(poolAdmin, amount);
    }

    // 8. haltSponsorPool
    function haltSponsorPool(bool isHalted) external onlyAdmin {
        isPoolHalted = isHalted;
        emit PoolHaltToggled(isHalted);
    }

    // 9. revokeRelayerStatus
    function revokeRelayerStatus(address relayer) external onlyAdmin {
        require(approvedRelayers[relayer], "NexusSponsor: Not approved");
        require(relayer != msg.sender, "NexusSponsor: Cannot revoke self");
        approvedRelayers[relayer] = false;
        emit RelayerRevoked(relayer);
    }

    // 10. updatePoolDescriptor
    function updatePoolDescriptor(string calldata newDescriptor) external onlyAdmin {
        require(bytes(newDescriptor).length > 0, "NexusSponsor: Empty string");
        poolDescriptor = newDescriptor;
        emit DescriptorUpdated(newDescriptor);
    }
}