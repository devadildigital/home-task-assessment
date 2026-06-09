// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/**
 * @title QuestEscrow
 * @dev Implement all functions so `test/QuestEscrow.assessment.test.ts` passes.
 */
contract QuestEscrow is ReentrancyGuard, Ownable {
    struct Quest {
        address poster;
        address worker;
        string title;
        string description;
        uint256 reward;
        address token;
        uint256 acceptDeadline;
        uint256 reviewPeriod;
        uint256 reviewDeadline;
        QuestStatus status;
        string deliverableUri;
    }

    mapping(uint256 => Quest) private quests;

    enum QuestStatus {
        Open,
        Accepted,
        Submitted,
        Completed,
        Cancelled,
        Refunded
    }

    uint256 public constant FEE_BPS = 300;
    uint256 public constant BPS_DENOMINATOR = 10_000;

    uint256 public questCount;
    mapping(address => uint256) public availableFees;

    constructor() Ownable(msg.sender) {}

    function _candidateStub() internal pure {
        revert("QuestEscrow: candidate implementation required");
    }

    function createQuest(
        string calldata title,
        string calldata description,
        uint256 reward,
        uint256 acceptDeadline,
        uint256 reviewPeriod,
        address token
    ) external payable returns (uint256) {
        require(bytes(title).length > 0, "Title is required");
        require(bytes(description).length > 0, "Description is required");
        require(reward > 0, "Reward must be grater than 0");
        require(acceptDeadline > block.timestamp, "Deadline is required");
        require(reviewPeriod > 0, "Review Period is required");
        
        questCount++;

        quests[questCount] = Quest({
            poster: msg.sender,
            worker: address(0),
            title: title,
            description: description,
            reward: reward,
            token: token,
            acceptDeadline: acceptDeadline,
            reviewPeriod: reviewPeriod,
            reviewDeadline: 0,
            status: QuestStatus.Open,
            deliverableUri: ""
        });

        if (token == address(0)) {
            require(msg.value == reward, "Incorrect ETH");
        } else {
            require(msg.value == 0, "ERC20 quest should not send ETH");
            bool success = IERC20(token).transferFrom(msg.sender, address(this), reward);
            require(success, "Token transfer failed");
        }

        return questCount;
    }

    function acceptQuest(uint256 questId) external {
        require(questId > 0, "Quest Id is required");

        Quest storage quest = quests[questId];

        require(quest.poster != address(0), "Quest not found");
        require(quest.status == QuestStatus.Open, "Quest is not open");
        require(block.timestamp <= quest.acceptDeadline, "Acceptance closed");

        quest.worker = msg.sender;
        quest.status = QuestStatus.Accepted;
    }

    function submitWork(uint256 questId, string calldata deliverableUri) external {
        require(questId > 0, "Quest Id is required");
        require(bytes(deliverableUri).length > 0, "Submission URL is required");

        Quest storage quest = quests[questId];

        require(quest.poster != address(0), "Quest not found");
        require(msg.sender == quest.worker, "You cannot submit work");

        quest.reviewDeadline = block.timestamp + quest.reviewPeriod;
        quest.deliverableUri = deliverableUri;
        quest.status = QuestStatus.Submitted;
    }

    function approveAndPay(uint256 questId) external {
        require(questId > 0, "Quest Id is required");

        Quest storage quest = quests[questId];

        require(quest.poster != address(0), "Quest not found");
        require(msg.sender == quest.poster, "Only poster");
        require(quest.status == QuestStatus.Submitted, "Not submitted");

        uint256 fee = (quest.reward * FEE_BPS) / BPS_DENOMINATOR;
        uint256 payout = quest.reward - fee;

        if (quest.token == address(0)) {
            payable(quest.worker).transfer(payout);
        } else {
            bool success = IERC20(quest.token).transfer(quest.worker, payout);
            require(success, "Token transfer failed");
        }

        availableFees[quest.token] += fee;
        quest.status = QuestStatus.Completed;
    }

    function claimTimeoutPayout(uint256 questId) external {
        require(questId > 0, "Quest Id is required");

        Quest storage quest = quests[questId];

        require(quest.poster != address(0), "Quest not found");
        require(msg.sender == quest.worker, "You cannot claim payout");
        require(quest.status == QuestStatus.Submitted, "Not submitted");
        require(block.timestamp > quest.reviewDeadline, "Quest is in review");

        uint256 fee = (quest.reward * FEE_BPS) / BPS_DENOMINATOR;
        uint256 payout = quest.reward - fee;

        if (quest.token == address(0)) {
            payable(quest.worker).transfer(payout);
        } else {
            bool success = IERC20(quest.token).transfer(quest.worker, payout);
            require(success, "Token transfer failed");
        }

        availableFees[quest.token] += fee;
        quest.status = QuestStatus.Completed;
    }

    function cancelQuest(uint256 questId) external {
        require(questId > 0, "Quest Id is required");

        Quest storage quest = quests[questId];

        require(quest.poster != address(0), "Quest not found");
        require(msg.sender == quest.poster, "You cannot cancel the quest");
        require(quest.status == QuestStatus.Open, "Quest is not open");

        if (quest.token == address(0)) {
            payable(quest.poster).transfer(quest.reward);
        } else {
            bool success = IERC20(quest.token).transfer(quest.poster, quest.reward);
            require(success, "Token transfer failed");
        }

        quest.status = QuestStatus.Cancelled;
    }

    function refundPoster(uint256 questId) external {
        require(questId > 0, "Quest Id is required");

        Quest storage quest = quests[questId];

        require(quest.poster != address(0), "Quest not found");
        require(msg.sender == quest.poster, "You cannot request to refund");
        require(quest.status == QuestStatus.Submitted, "Not Submitted");
        require(block.timestamp > quest.reviewDeadline, "Review period active");

        if (quest.token == address(0)) {
            payable(quest.poster).transfer(quest.reward);
        } else {
            bool success = IERC20(quest.token).transfer(quest.poster, quest.reward);
            require(success, "Token transfer failed");
        }

        quest.status = QuestStatus.Refunded;
    }

    function withdrawFees(address token) external onlyOwner {
        uint256 totalFees = availableFees[token];

        require(totalFees > 0, "Insufficiant balance");

        availableFees[token] = 0;

        if (token == address(0)) {
            payable(owner()).transfer(totalFees);
        } else {
            IERC20(token).transfer(owner(), totalFees);
        }
    }

    function getAvailableFees(address token) external view returns (uint256) {
        return availableFees[token];
    }

    function getQuest(uint256 questId) external view returns (Quest memory) {
        require(questId > 0, "Quest Id is required");

        Quest memory quest = quests[questId];

        require(quest.poster != address(0), "Quest not found");

        return quest;
    }
}
