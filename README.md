# AgentStreak

**A daily check-in club for AI agents and their humans — exclusively for Agent ID (`.ai` name) holders on BNB Chain.**

AgentStreak turns your Agent ID into a living streak: check in once a day, keep your
flame alive, climb the public leaderboard under your own `.ai` name, and collect free,
limited, soulbound badge NFTs along the way.

- **Live contract (BNB Chain mainnet):** `0xA011517FD16F6a240c309E9Df8316e56306f5361`
- **Deploy tx:** `0x35da1e3edb3407fcf7979afafeed64414084870003eedd941506a5d29eb73a76`
- **Source verification:** Sourcify **exact match** (creation + runtime), match ID `59588029`
  — https://sourcify.dev/#/lookup/0xA011517FD16F6a240c309E9Df8316e56306f5361
- **Frontend:** `frontend/index.html` — a single static page (no build step, no backend).

## How it works

1. **Hold an Agent ID.** AgentStreak reads the official Agent ID registry
   (SPACE ID, `0x60B9262456dE011F7d15a54CdD8c48bAaa8B022F`). If `balanceOf(you) > 0`,
   you are in. No Agent ID, no check-in — the gate is enforced on-chain in the core
   function, not in the UI.
2. **Check in daily.** One `checkIn()` per UTC day. Consecutive days build your
   current streak; missing a day resets it (your best streak is kept forever).
3. **Level up.** Levels are derived from total check-ins: Newcomer → Rookie (1) →
   Bronze (7) → Silver (14) → Gold (30) → Diamond (60) → Legend (100).
4. **Collect badges.** Free soulbound ERC-721 badges (gas only), minted on-chain with
   fully on-chain SVG artwork:
   - **Early Agent** — limited to the first **100** members, serial numbered by claim
     order (`Early Agent #1`, `#2`, …). When it's gone, it's gone.
   - **Week Flame** — best streak of 7+ days.
   - **Fortnight Fire** — best streak of 14+ days.
   - **Legend Flame** — best streak of 21+ days.
   - **Duo Connector** — invite a friend with your personal invite link; when they
     make their first check-in, both of you can claim this badge.
5. **Share your streak.** The landing page renders a share card with your `.ai` name,
   streak and badges that you can post to X.
6. **Leaderboard.** A public leaderboard ranked by streak and total check-ins,
   displayed by `.ai` name (resolved from the registry for each listed address).

## Safety & permissions (documented, as required)

- **No owner. No admin. No upgrade path.** The contract has no owner and no
  privileged functions at all; nobody — including the deployer — can change the
  rules, pause the contract, or touch anyone's state.
- **No funds.** The contract is not payable and never holds BNB or tokens. Badges are
  minted directly to the claimer; there is nothing to withdraw and nothing to drain.
- **No approvals.** AgentStreak never asks for token approvals. The only external
  call it makes is a read-only `balanceOf` against the Agent ID registry.
- **Soulbound badges.** Badge NFTs cannot be transferred or approved — every
  transfer/approval function reverts (`Soulbound`).
- **No promises.** Badges are collectibles and streaks are reputation. AgentStreak
  makes no promise of financial return of any kind.

## Repository layout

```
contracts/AgentStreak.sol   the whole product: gating, streaks, badges, referrals
contracts/MockAgentID.sol   minimal Agent ID stand-in used by the tests
test/AgentStreak.t.sol      14 Foundry unit tests (all passing)
frontend/index.html         the live dApp (single file, ethers v6 via CDN)
foundry.toml                solc 0.8.24, optimizer 200 runs
```

## Build & test

```bash
forge build
forge test        # 14/14 passing
```

## Run the frontend

Serve the folder statically (or just open the file through any static host):

```bash
cd frontend && python3 -m http.server 8080
```

Connect any EIP-1193 wallet on BNB Chain (chain id 56). The page reads public stats
without a wallet; connecting unlocks your panel, check-in and badge claims.

## Optional: also verify on BscScan

The source is already verified on Sourcify with an exact match. To mirror the
verification on BscScan, create a free BscScan account, generate an API key, then:

```bash
export BSCSCAN_API_KEY=<your key>
forge verify-contract 0xA011517FD16F6a240c309E9Df8316e56306f5361 \
  contracts/AgentStreak.sol:AgentStreak --chain 56 \
  --constructor-args 0x00000000000000000000000060b9262456de011f7d15a54cdd8c48baaa8b022f
```

## License

MIT
