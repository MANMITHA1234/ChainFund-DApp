// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

/**
 * @title CrowdFund
 * @dev A decentralized crowdfunding platform built on Ethereum
 * @author CN6035 - Mobile & Distributed Systems Project
 */
contract CrowdFund {

    // ─── Data Structures ───────────────────────────────────────────────────────

    struct Campaign {
        uint256 id;
        address payable owner;
        string title;
        string description;
        uint256 goal;          // in wei
        uint256 deadline;      // unix timestamp
        uint256 amountRaised;
        bool withdrawn;
        bool exists;
    }

    // ─── State Variables ────────────────────────────────────────────────────────

    uint256 public campaignCount = 0;
    mapping(uint256 => Campaign) public campaigns;
    mapping(uint256 => mapping(address => uint256)) public donations; // campaignId => donor => amount

    // ─── Events ─────────────────────────────────────────────────────────────────

    event CampaignCreated(
        uint256 indexed id,
        address indexed owner,
        string title,
        uint256 goal,
        uint256 deadline
    );

    event DonationMade(
        uint256 indexed campaignId,
        address indexed donor,
        uint256 amount
    );

    event FundsWithdrawn(
        uint256 indexed campaignId,
        address indexed owner,
        uint256 amount
    );

    event RefundIssued(
        uint256 indexed campaignId,
        address indexed donor,
        uint256 amount
    );

    // ─── Modifiers ───────────────────────────────────────────────────────────────

    modifier campaignExists(uint256 _id) {
        require(campaigns[_id].exists, "Campaign does not exist");
        _;
    }

    modifier onlyOwner(uint256 _id) {
        require(msg.sender == campaigns[_id].owner, "Only campaign owner can call this");
        _;
    }

    modifier notExpired(uint256 _id) {
        require(block.timestamp < campaigns[_id].deadline, "Campaign has expired");
        _;
    }

    modifier isExpired(uint256 _id) {
        require(block.timestamp >= campaigns[_id].deadline, "Campaign has not ended yet");
        _;
    }

    // ─── Functions ───────────────────────────────────────────────────────────────

    /**
     * @dev Create a new fundraising campaign
     * @param _title Campaign title
     * @param _description Campaign description
     * @param _goal Funding goal in wei
     * @param _durationDays Number of days the campaign runs
     */
    function createCampaign(
        string memory _title,
        string memory _description,
        uint256 _goal,
        uint256 _durationDays
    ) external returns (uint256) {
        require(bytes(_title).length > 0, "Title cannot be empty");
        require(_goal > 0, "Goal must be greater than zero");
        require(_durationDays > 0 && _durationDays <= 90, "Duration must be 1-90 days");

        campaignCount++;
        uint256 deadline = block.timestamp + (_durationDays * 1 days);

        campaigns[campaignCount] = Campaign({
            id: campaignCount,
            owner: payable(msg.sender),
            title: _title,
            description: _description,
            goal: _goal,
            deadline: deadline,
            amountRaised: 0,
            withdrawn: false,
            exists: true
        });

        emit CampaignCreated(campaignCount, msg.sender, _title, _goal, deadline);
        return campaignCount;
    }

    /**
     * @dev Donate ETH to a campaign
     * @param _campaignId ID of the campaign to donate to
     */
    function donate(uint256 _campaignId)
        external
        payable
        campaignExists(_campaignId)
        notExpired(_campaignId)
    {
        require(msg.value > 0, "Donation must be greater than zero");

        campaigns[_campaignId].amountRaised += msg.value;
        donations[_campaignId][msg.sender] += msg.value;

        emit DonationMade(_campaignId, msg.sender, msg.value);
    }

    /**
     * @dev Withdraw funds if goal is met (only campaign owner, after deadline)
     * @param _campaignId ID of the campaign
     */
    function withdrawFunds(uint256 _campaignId)
        external
        campaignExists(_campaignId)
        onlyOwner(_campaignId)
        isExpired(_campaignId)
    {
        Campaign storage campaign = campaigns[_campaignId];
        require(!campaign.withdrawn, "Funds already withdrawn");
        require(campaign.amountRaised >= campaign.goal, "Funding goal not reached");

        campaign.withdrawn = true;
        uint256 amount = campaign.amountRaised;
        campaign.owner.transfer(amount);

        emit FundsWithdrawn(_campaignId, msg.sender, amount);
    }

    /**
     * @dev Get a refund if campaign failed to reach goal after deadline
     * @param _campaignId ID of the campaign
     */
    function claimRefund(uint256 _campaignId)
        external
        campaignExists(_campaignId)
        isExpired(_campaignId)
    {
        Campaign storage campaign = campaigns[_campaignId];
        require(campaign.amountRaised < campaign.goal, "Campaign succeeded, no refund");
        require(!campaign.withdrawn, "Funds already withdrawn");

        uint256 donatedAmount = donations[_campaignId][msg.sender];
        require(donatedAmount > 0, "No donations to refund");

        donations[_campaignId][msg.sender] = 0;
        payable(msg.sender).transfer(donatedAmount);

        emit RefundIssued(_campaignId, msg.sender, donatedAmount);
    }

    /**
     * @dev Get campaign details
     * @param _campaignId ID of the campaign
     */
    function getCampaign(uint256 _campaignId)
        external
        view
        campaignExists(_campaignId)
        returns (
            uint256 id,
            address owner,
            string memory title,
            string memory description,
            uint256 goal,
            uint256 deadline,
            uint256 amountRaised,
            bool withdrawn,
            bool goalReached
        )
    {
        Campaign storage c = campaigns[_campaignId];
        return (
            c.id,
            c.owner,
            c.title,
            c.description,
            c.goal,
            c.deadline,
            c.amountRaised,
            c.withdrawn,
            c.amountRaised >= c.goal
        );
    }

    /**
     * @dev Get donation amount for a specific donor on a campaign
     */
    function getDonation(uint256 _campaignId, address _donor)
        external
        view
        returns (uint256)
    {
        return donations[_campaignId][_donor];
    }

    /**
     * @dev Get total number of campaigns
     */
    function getTotalCampaigns() external view returns (uint256) {
        return campaignCount;
    }
}
