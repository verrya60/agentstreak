// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice Minimal interface of the SPACE ID Agent ID registry (ERC-721, non-transferable).
interface IAgentIDRegistry {
    function balanceOf(address account) external view returns (uint256);
}

/// @title AgentStreak — daily check-in club for Agent ID holders
/// @notice Holders of an Agent ID (name.ai) check in once per day to build a streak,
///         climb levels, and claim free soulbound badge NFTs: a limited "Early Agent"
///         series, streak milestone badges (7/14/21 days), and a Duo badge for referrals.
/// @dev Safety / permission model (documented for review):
///      - The contract holds NO user assets and has NO payable functions.
///      - There is NO owner and NO admin function of any kind: nobody can pause,
///        mint at will, change rules, or withdraw anything. The Agent ID registry
///        address is immutable, set once in the constructor.
///      - Badges are soulbound: every transfer/approval function reverts.
///      - The only external call is a read-only balanceOf() on the Agent ID registry.
contract AgentStreak {
    // ---------------------------------------------------------------------
    // Badge NFT identity (this contract is also a minimal soulbound ERC-721)
    // ---------------------------------------------------------------------
    string public constant name = "AgentStreak Badge";
    string public constant symbol = "ASB";

    uint8 public constant BADGE_EARLY = 0;
    uint8 public constant BADGE_STREAK7 = 1;
    uint8 public constant BADGE_STREAK14 = 2;
    uint8 public constant BADGE_STREAK21 = 3;
    uint8 public constant BADGE_DUO = 4;

    uint256 internal constant EARLY_CAP_VALUE = 100;

    /// @notice The Agent ID registry (SPACE ID) on BNB Chain. Immutable.
    IAgentIDRegistry public immutable registry;

    // ---------------------------------------------------------------------
    // Check-in state
    // ---------------------------------------------------------------------
    struct UserInfo {
        uint256 totalCheckIns;
        uint256 currentStreak;
        uint256 bestStreak;
        uint256 lastCheckInDay;
        bool joined;
        uint256 referralCount;
        address referredBy;
    }

    mapping(address => UserInfo) private _users;
    address[] private _userList;
    mapping(uint256 => uint256) public checkInsPerDay;

    /// @notice Number of unique Agent ID holders who have ever checked in.
    uint256 public holdersJoined;

    // ---------------------------------------------------------------------
    // Badge state
    // ---------------------------------------------------------------------
    uint256 private _nextTokenId = 1;
    uint256 public earlyMinted;
    mapping(uint256 => address) private _owners;
    mapping(address => uint256) private _badgeBalances;
    mapping(uint256 => uint8) private _badgeType;
    mapping(uint256 => uint256) private _badgeSerial;
    mapping(address => mapping(uint8 => bool)) private _hasBadge;

    // ---------------------------------------------------------------------
    // Events
    // ---------------------------------------------------------------------
    event CheckedIn(address indexed user, uint256 day, uint256 currentStreak, uint256 totalCheckIns);
    event Referred(address indexed referrer, address indexed invitee);
    event BadgeClaimed(address indexed user, uint8 badgeType, uint256 tokenId, uint256 serial);
    event Transfer(address indexed from, address indexed to, uint256 indexed tokenId);

    constructor(address registry_) {
        require(registry_ != address(0), "registry is zero");
        registry = IAgentIDRegistry(registry_);
    }

    // ---------------------------------------------------------------------
    // Core: daily check-in
    // ---------------------------------------------------------------------
    /// @notice Check in for today. Only Agent ID holders can check in.
    /// @param referrer Optional inviter address (only used on your very first
    ///        check-in; the inviter must already be a joined member). Pass
    ///        address(0) for no referral. This is an invite link shared by the
    ///        inviter themselves — never a name-to-wallet lookup.
    function checkIn(address referrer) external {
        require(registry.balanceOf(msg.sender) > 0, "Agent ID required");
        uint256 today = block.timestamp / 1 days;
        UserInfo storage u = _users[msg.sender];
        require(!u.joined || u.lastCheckInDay != today, "Already checked in today");

        if (!u.joined) {
            u.joined = true;
            _userList.push(msg.sender);
            holdersJoined++;
            if (
                referrer != address(0) && referrer != msg.sender && _users[referrer].joined
                    && registry.balanceOf(referrer) > 0
            ) {
                u.referredBy = referrer;
                _users[referrer].referralCount++;
                emit Referred(referrer, msg.sender);
            }
        }

        if (u.lastCheckInDay + 1 == today) {
            u.currentStreak++;
        } else {
            u.currentStreak = 1;
        }
        u.totalCheckIns++;
        if (u.currentStreak > u.bestStreak) u.bestStreak = u.currentStreak;
        u.lastCheckInDay = today;
        checkInsPerDay[today]++;

        emit CheckedIn(msg.sender, today, u.currentStreak, u.totalCheckIns);
    }

    // ---------------------------------------------------------------------
    // Badge claims (free, gas only, one of each type per holder)
    // ---------------------------------------------------------------------
    /// @notice Claim the limited "Early Agent" badge. Serial number = claim order.
    function claimEarly() external {
        require(registry.balanceOf(msg.sender) > 0, "Agent ID required");
        require(_users[msg.sender].totalCheckIns >= 1, "Check in first");
        require(!_hasBadge[msg.sender][BADGE_EARLY], "Already claimed");
        require(earlyMinted < EARLY_CAP_VALUE, "Early series complete");
        earlyMinted++;
        _mintBadge(msg.sender, BADGE_EARLY, earlyMinted);
    }

    /// @notice Claim a streak milestone badge. milestone must be 7, 14 or 21
    ///         (uses your best-ever streak, so you cannot miss the window).
    function claimStreakBadge(uint8 milestone) external {
        uint8 t;
        if (milestone == 7) t = BADGE_STREAK7;
        else if (milestone == 14) t = BADGE_STREAK14;
        else if (milestone == 21) t = BADGE_STREAK21;
        else revert("Bad milestone");
        require(_users[msg.sender].bestStreak >= milestone, "Streak too short");
        require(!_hasBadge[msg.sender][t], "Already claimed");
        _mintBadge(msg.sender, t, 0);
    }

    /// @notice Claim the Duo badge: available to inviters (1+ successful invite)
    ///         and to invitees who joined through an invite link.
    function claimDuo() external {
        require(claimableDuo(msg.sender), "No duo yet");
        _mintBadge(msg.sender, BADGE_DUO, 0);
    }

    function _mintBadge(address to, uint8 badgeType, uint256 serial) internal {
        uint256 tokenId = _nextTokenId++;
        _owners[tokenId] = to;
        _badgeBalances[to]++;
        _badgeType[tokenId] = badgeType;
        _badgeSerial[tokenId] = serial;
        _hasBadge[to][badgeType] = true;
        emit Transfer(address(0), to, tokenId);
        emit BadgeClaimed(to, badgeType, tokenId, serial);
    }

    // ---------------------------------------------------------------------
    // Views for the frontend / leaderboard
    // ---------------------------------------------------------------------
    function getUser(address a)
        external
        view
        returns (
            uint256 totalCheckIns,
            uint256 currentStreak,
            uint256 bestStreak,
            uint256 lastCheckInDay,
            bool joined,
            uint256 referralCount,
            address referredBy
        )
    {
        UserInfo storage u = _users[a];
        return (u.totalCheckIns, u.currentStreak, u.bestStreak, u.lastCheckInDay, u.joined, u.referralCount, u.referredBy);
    }

    /// @notice Progressive level from total check-ins:
    ///         0 Newcomer, 1 Rookie (1+), 2 Bronze (7+), 3 Silver (14+),
    ///         4 Gold (30+), 5 Diamond (60+), 6 Legend (100+).
    function levelOf(address a) external view returns (uint8 level, string memory levelName) {
        uint256 t = _users[a].totalCheckIns;
        if (t >= 100) return (6, "Legend");
        if (t >= 60) return (5, "Diamond");
        if (t >= 30) return (4, "Gold");
        if (t >= 14) return (3, "Silver");
        if (t >= 7) return (2, "Bronze");
        if (t >= 1) return (1, "Rookie");
        return (0, "Newcomer");
    }

    function todayCheckIns() external view returns (uint256) {
        return checkInsPerDay[block.timestamp / 1 days];
    }

    function userCount() external view returns (uint256) {
        return _userList.length;
    }

    function userAt(uint256 i) external view returns (address) {
        return _userList[i];
    }

    function hasBadge(address user, uint8 badgeType) external view returns (bool) {
        return _hasBadge[user][badgeType];
    }

    function earlyCap() public pure returns (uint256) {
        return EARLY_CAP_VALUE;
    }

    function claimableDuo(address a) public view returns (bool) {
        if (_hasBadge[a][BADGE_DUO]) return false;
        return _users[a].referredBy != address(0) || _users[a].referralCount > 0;
    }

    // ---------------------------------------------------------------------
    // Minimal soulbound ERC-721
    // ---------------------------------------------------------------------
    function balanceOf(address account) external view returns (uint256) {
        require(account != address(0), "zero address");
        return _badgeBalances[account];
    }

    function ownerOf(uint256 tokenId) external view returns (address) {
        address o = _owners[tokenId];
        require(o != address(0), "nonexistent token");
        return o;
    }

    function badgeTypeOf(uint256 tokenId) external view returns (uint8) {
        require(_owners[tokenId] != address(0), "nonexistent token");
        return _badgeType[tokenId];
    }

    function badgeSerialOf(uint256 tokenId) external view returns (uint256) {
        require(_owners[tokenId] != address(0), "nonexistent token");
        return _badgeSerial[tokenId];
    }

    function supportsInterface(bytes4 interfaceId) external pure returns (bool) {
        return interfaceId == 0x01ffc9a7 // ERC-165
            || interfaceId == 0x80ac58cd // ERC-721
            || interfaceId == 0x5b5e139f; // ERC-721 Metadata
    }

    // Soulbound: all transfer and approval entry points revert.
    function transferFrom(address, address, uint256) external pure {
        revert("Soulbound: non-transferable");
    }

    function safeTransferFrom(address, address, uint256) external pure {
        revert("Soulbound: non-transferable");
    }

    function safeTransferFrom(address, address, uint256, bytes calldata) external pure {
        revert("Soulbound: non-transferable");
    }

    function approve(address, uint256) external pure {
        revert("Soulbound: non-transferable");
    }

    function setApprovalForAll(address, bool) external pure {
        revert("Soulbound: non-transferable");
    }

    function getApproved(uint256) external pure returns (address) {
        return address(0);
    }

    function isApprovedForAll(address, address) external pure returns (bool) {
        return false;
    }

    // ---------------------------------------------------------------------
    // Token metadata: fully on-chain JSON + SVG
    // ---------------------------------------------------------------------
    function tokenURI(uint256 tokenId) external view returns (string memory) {
        require(_owners[tokenId] != address(0), "nonexistent token");
        uint8 t = _badgeType[tokenId];
        string memory title = _badgeTitle(t);
        string memory serialStr = t == BADGE_EARLY ? _toString(_badgeSerial[tokenId]) : "-";
        string memory svg = string(
            abi.encodePacked(
                "<svg xmlns='http://www.w3.org/2000/svg' width='640' height='640' viewBox='0 0 640 640'>",
                "<defs><linearGradient id='g' x1='0' y1='0' x2='1' y2='1'>",
                "<stop offset='0' stop-color='#7c3aed'/><stop offset='1' stop-color='#f97316'/>",
                "</linearGradient></defs>",
                "<rect width='640' height='640' rx='48' fill='url(#g)'/>",
                "<text x='320' y='240' font-family='sans-serif' font-size='44' font-weight='bold' fill='#ffffff' text-anchor='middle'>AgentStreak</text>",
                "<text x='320' y='330' font-family='sans-serif' font-size='52' font-weight='bold' fill='#ffffff' text-anchor='middle'>",
                title,
                "</text>",
                "<text x='320' y='410' font-family='sans-serif' font-size='36' fill='#ffe9d6' text-anchor='middle'>#",
                serialStr,
                "</text>",
                "<text x='320' y='560' font-family='sans-serif' font-size='24' fill='#ffffff' text-anchor='middle'>Soulbound Badge</text>",
                "</svg>"
            )
        );
        string memory json = string(
            abi.encodePacked(
                '{"name":"AgentStreak Badge: ',
                title,
                " #",
                _toString(tokenId),
                '","description":"A free soulbound badge from AgentStreak, the daily check-in club for Agent ID holders. Non-transferable. Carries no monetary value and promises no returns.",',
                '"image":"data:image/svg+xml;base64,',
                _base64(bytes(svg)),
                '","attributes":[{"trait_type":"Badge","value":"',
                title,
                '"},{"trait_type":"Serial","value":"',
                serialStr,
                '"}]}'
            )
        );
        return string(abi.encodePacked("data:application/json;base64,", _base64(bytes(json))));
    }

    function _badgeTitle(uint8 t) internal pure returns (string memory) {
        if (t == BADGE_EARLY) return "Early Agent";
        if (t == BADGE_STREAK7) return "Week Flame";
        if (t == BADGE_STREAK14) return "Fortnight Fire";
        if (t == BADGE_STREAK21) return "Legend Flame";
        return "Duo Connector";
    }

    function _toString(uint256 v) internal pure returns (string memory) {
        if (v == 0) return "0";
        uint256 len;
        uint256 n = v;
        while (n > 0) {
            len++;
            n /= 10;
        }
        bytes memory b = new bytes(len);
        while (v > 0) {
            b[--len] = bytes1(uint8(48 + (v % 10)));
            v /= 10;
        }
        return string(b);
    }

    function _base64(bytes memory data) internal pure returns (string memory) {
        bytes memory table = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
        if (data.length == 0) return "";
        uint256 encodedLen = 4 * ((data.length + 2) / 3);
        bytes memory result = new bytes(encodedLen);
        uint256 i;
        uint256 j;
        for (; i + 3 <= data.length; i += 3) {
            uint256 n = (uint256(uint8(data[i])) << 16) | (uint256(uint8(data[i + 1])) << 8) | uint256(uint8(data[i + 2]));
            result[j++] = table[(n >> 18) & 63];
            result[j++] = table[(n >> 12) & 63];
            result[j++] = table[(n >> 6) & 63];
            result[j++] = table[n & 63];
        }
        uint256 rem = data.length - i;
        if (rem == 1) {
            uint256 n = uint256(uint8(data[i])) << 16;
            result[j++] = table[(n >> 18) & 63];
            result[j++] = table[(n >> 12) & 63];
            result[j++] = "=";
            result[j++] = "=";
        } else if (rem == 2) {
            uint256 n = (uint256(uint8(data[i])) << 16) | (uint256(uint8(data[i + 1])) << 8);
            result[j++] = table[(n >> 18) & 63];
            result[j++] = table[(n >> 12) & 63];
            result[j++] = table[(n >> 6) & 63];
            result[j++] = "=";
        }
        return string(result);
    }
}
