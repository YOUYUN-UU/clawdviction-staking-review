// SPDX-License-Identifier: MIT
pragma solidity 0.8.33;

/// @title ClawdVictionStaking
/// @notice Simple staking vault with linear reward accrual.
contract ClawdVictionStaking {
    struct Stake {
        uint256 amount;
        uint256 rewardDebt;
        uint256 since;
    }

    address public immutable token;
    address public immutable rewardToken;
    uint256 public rewardRate; // reward units per second per 1e18 staked
    uint256 public accRewardPerShare;
    uint256 public lastUpdate;
    uint256 public totalStaked;

    mapping(address => Stake) public stakes;

    event Staked(address indexed user, uint256 amount);
    event Unstaked(address indexed user, uint256 amount, uint256 reward);

    constructor(address _token, address _rewardToken, uint256 _rewardRate) {
        token = _token;
        rewardToken = _rewardToken;
        rewardRate = _rewardRate;
        lastUpdate = block.timestamp;
    }

    function _accrue() internal {
        uint256 dt = block.timestamp - lastUpdate;
        if (dt > 0 && totalStaked > 0) {
            accRewardPerShare += (dt * rewardRate * 1e18) / totalStaked;
        }
        lastUpdate = block.timestamp;
    }

    function stake(uint256 amount) external {
        require(amount > 0, "amount");
        _accrue();
        Stake storage s = stakes[msg.sender];
        s.amount += amount;
        s.rewardDebt = (s.amount * accRewardPerShare) / 1e18;
        s.since = block.timestamp;
        totalStaked += amount;
        require(IERC20(token).transferFrom(msg.sender, address(this), amount), "transferFrom");
        emit Staked(msg.sender, amount);
    }

    function pendingReward(address user) public view returns (uint256) {
        Stake storage s = stakes[user];
        uint256 acc = accRewardPerShare;
        uint256 dt = block.timestamp - lastUpdate;
        if (dt > 0 && totalStaked > 0) {
            acc += (dt * rewardRate * 1e18) / totalStaked;
        }
        return (s.amount * acc) / 1e18 - s.rewardDebt;
    }

    function unstake(uint256 amount) external {
        Stake storage s = stakes[msg.sender];
        require(s.amount >= amount, "amount");
        _accrue();
        uint256 reward = (s.amount * accRewardPerShare) / 1e18 - s.rewardDebt;
        s.amount -= amount;
        s.rewardDebt = (s.amount * accRewardPerShare) / 1e18;
        totalStaked -= amount;
        require(IERC20(token).transfer(msg.sender, amount), "transfer");
        if (reward > 0) require(IERC20(rewardToken).transfer(msg.sender, reward), "reward");
        emit Unstaked(msg.sender, amount, reward);
    }
}

interface IERC20 {
    function transfer(address to, uint256 amount) external returns (bool);
    function transferFrom(address from, address to, uint256 amount) external returns (bool);
}
