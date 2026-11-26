// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {AgentStreak} from "../contracts/AgentStreak.sol";
import {MockAgentID} from "../contracts/MockAgentID.sol";

contract AgentStreakTest is Test {
    MockAgentID internal registry;
    AgentStreak internal club;

    address internal alice = address(0xA11CE);
    address internal bob = address(0xB0B);
    address internal carol = address(0xCA401);
    address internal dave = address(0xDA9E);

    uint256 internal constant T0 = 1_763_107_200; // 2026-11-18-ish, arbitrary

    function setUp() public {
        vm.warp(T0);
        registry = new MockAgentID();
        club = new AgentStreak(address(registry));
        registry.setBalance(alice, 1);
        registry.setBalance(bob, 1);
        registry.setBalance(dave, 1);
        // carol holds no Agent ID
    }

    // ------------------------------------------------------------- check-in
    function testNonHolderCannotCheckIn() public {
        vm.prank(carol);
        vm.expectRevert("Agent ID required");
        club.checkIn(address(0));
    }

    function testHolderCanCheckIn() public {
        vm.prank(alice);
        club.checkIn(address(0));
        (uint256 total, uint256 streak, uint256 best, , bool joined, , ) = club.getUser(alice);
        assertEq(total, 1);
        assertEq(streak, 1);
        assertEq(best, 1);
        assertTrue(joined);
        assertEq(club.holdersJoined(), 1);
        assertEq(club.todayCheckIns(), 1);
        assertEq(club.userCount(), 1);
        assertEq(club.userAt(0), alice);
    }

    function testDoubleCheckInSameDayReverts() public {
        vm.startPrank(alice);
        club.checkIn(address(0));
        vm.expectRevert("Already checked in today");
        club.checkIn(address(0));
        vm.stopPrank();
    }

    function testStreakIncrementsThenResets() public {
        vm.prank(alice);
        club.checkIn(address(0)); // day 0
        vm.warp(T0 + 1 days);
        vm.prank(alice);
        club.checkIn(address(0)); // day 1 -> streak 2
        vm.warp(T0 + 2 days);
        vm.prank(alice);
        club.checkIn(address(0)); // day 2 -> streak 3
        (, uint256 streak, uint256 best, , , , ) = club.getUser(alice);
        assertEq(streak, 3);
        assertEq(best, 3);
        vm.warp(T0 + 4 days); // skip day 3
        vm.prank(alice);
        club.checkIn(address(0)); // streak resets to 1, best stays 3
        (, streak, best, , , , ) = club.getUser(alice);
        assertEq(streak, 1);
        assertEq(best, 3);
    }

    function testLevels() public {
        (uint8 lvl, string memory nm) = club.levelOf(alice);
        assertEq(lvl, 0);
        assertEq(nm, "Newcomer");
        vm.prank(alice);
        club.checkIn(address(0));
        (lvl, nm) = club.levelOf(alice);
        assertEq(lvl, 1);
        assertEq(nm, "Rookie");
        for (uint256 d = 1; d < 7; d++) {
            vm.warp(T0 + d * 1 days);
            vm.prank(alice);
            club.checkIn(address(0));
        }
        (lvl, nm) = club.levelOf(alice);
        assertEq(lvl, 2);
        assertEq(nm, "Bronze");
    }

    // ------------------------------------------------------------- early badge
    function testEarlyBadgeSerialOrder() public {
        vm.prank(alice);
        club.checkIn(address(0));
        vm.prank(bob);
        club.checkIn(address(0));

        vm.prank(alice);
        club.claimEarly(); // serial 1, tokenId 1
        vm.prank(bob);
        club.claimEarly(); // serial 2, tokenId 2

        assertEq(club.earlyMinted(), 2);
        assertEq(club.ownerOf(1), alice);
        assertEq(club.ownerOf(2), bob);
        assertEq(club.badgeSerialOf(1), 1);
        assertEq(club.badgeSerialOf(2), 2);
        assertTrue(club.hasBadge(alice, 0));
        assertEq(club.balanceOf(alice), 1);

        vm.prank(alice);
        vm.expectRevert("Already claimed");
        club.claimEarly();
    }

    function testEarlyBadgeRequiresCheckInAndHolder() public {
        vm.prank(dave); // holder but never checked in
        vm.expectRevert("Check in first");
        club.claimEarly();
        vm.prank(carol); // not a holder
        vm.expectRevert("Agent ID required");
        club.claimEarly();
    }

    function testEarlyBadgeCap() public {
        for (uint256 i = 0; i < 101; i++) {
            address u = address(uint160(0x10000 + i));
            registry.setBalance(u, 1);
            vm.prank(u);
            club.checkIn(address(0));
            if (i < 100) {
                vm.prank(u);
                club.claimEarly();
            } else {
                vm.prank(u);
                vm.expectRevert("Early series complete");
                club.claimEarly();
            }
        }
        assertEq(club.earlyMinted(), 100);
        assertEq(club.earlyCap(), 100);
    }

    // ------------------------------------------------------------- streak badges
    function testStreakBadgeGating() public {
        vm.prank(alice);
        club.checkIn(address(0));
        vm.prank(alice);
        vm.expectRevert("Streak too short");
        club.claimStreakBadge(7);

        for (uint256 d = 1; d < 7; d++) {
            vm.warp(T0 + d * 1 days);
            vm.prank(alice);
            club.checkIn(address(0));
        }
        vm.prank(alice);
        club.claimStreakBadge(7);
        assertTrue(club.hasBadge(alice, 1));

        vm.prank(alice);
        vm.expectRevert("Streak too short");
        club.claimStreakBadge(14);

        vm.prank(alice);
        vm.expectRevert("Bad milestone");
        club.claimStreakBadge(10);
    }

    // ------------------------------------------------------------- referral / duo
    function testReferralBindingAndDuo() public {
        vm.prank(bob);
        club.checkIn(address(0)); // inviter joins first

        vm.prank(alice);
        club.checkIn(bob); // invitee joins via bob's link

        (, , , , , uint256 bobRefs, ) = club.getUser(bob);
        (, , , , , , address aliceRefBy) = club.getUser(alice);
        assertEq(bobRefs, 1);
        assertEq(aliceRefBy, bob);

        assertTrue(club.claimableDuo(alice));
        assertTrue(club.claimableDuo(bob));
        assertFalse(club.claimableDuo(dave)); // no referral relation

        vm.prank(alice);
        club.claimDuo();
        vm.prank(bob);
        club.claimDuo();
        assertTrue(club.hasBadge(alice, 4));
        assertTrue(club.hasBadge(bob, 4));
        assertFalse(club.claimableDuo(alice)); // already has it

        vm.prank(dave);
        vm.expectRevert("No duo yet");
        club.claimDuo();
    }

    function testReferrerMustBeJoined() public {
        // dave is a holder but has NOT joined yet -> referral must not bind
        vm.prank(alice);
        club.checkIn(dave);
        (, , , , , , address refBy) = club.getUser(alice);
        assertEq(refBy, address(0));
    }

    function testSelfReferralIgnored() public {
        vm.prank(alice);
        club.checkIn(alice);
        (, , , , , uint256 refs, address refBy) = club.getUser(alice);
        assertEq(refs, 0);
        assertEq(refBy, address(0));
    }

    // ------------------------------------------------------------- soulbound
    function testSoulboundTransfersRevert() public {
        vm.prank(alice);
        club.checkIn(address(0));
        vm.prank(alice);
        club.claimEarly();

        vm.prank(alice);
        vm.expectRevert("Soulbound: non-transferable");
        club.transferFrom(alice, bob, 1);

        vm.prank(alice);
        vm.expectRevert("Soulbound: non-transferable");
        club.approve(bob, 1);

        assertTrue(club.supportsInterface(0x80ac58cd));
        assertEq(club.getApproved(1), address(0));
        assertFalse(club.isApprovedForAll(alice, bob));
    }

    function testTokenURI() public {
        vm.prank(alice);
        club.checkIn(address(0));
        vm.prank(alice);
        club.claimEarly();
        string memory uri = club.tokenURI(1);
        bytes memory b = bytes(uri);
        assertTrue(b.length > 100);
        // prefix check: data:application/json;base64,
        bytes memory prefix = bytes("data:application/json;base64,");
        for (uint256 i = 0; i < prefix.length; i++) {
            assertEq(b[i], prefix[i]);
        }
        vm.expectRevert("nonexistent token");
        club.tokenURI(999);
    }
}
