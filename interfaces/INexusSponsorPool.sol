// SPDX-License-Identifier: MIT
pragma solidity 0.8.37;
interface INexusSponsorPool {
    function createSponsorCampaign(uint256 maxRebateWei, bytes32 dappHash) external payable returns (uint256);
    function executeSponsoredRebate(uint256 campaignId, address payable user, uint256 rebateWei) external;
    function cancelSponsorCampaign(uint256 campaignId) external;
}
