# AgentStreak — Hackathon Submission Draft

> Do NOT submit yet — parent confirms with the user first.
> Event: Binance Agent ID Hackathon (Binance Wallet × BNB Chain), submission period
> 2026-11-18 08:00 UTC → 2026-12-09 08:00 UTC.

## Submission fields

- **Project name:** AgentStreak
- **Website:** the static dApp in `frontend/index.html` (host `frontend/` on any
  static host / GitHub Pages from the public repo, then put the URL here).
  Repo: https://github.com/verrya60/agentstreak (once created — see notes below)
- **Contract address(es):**
  - AgentStreak (BNB Chain mainnet): `0xA011517FD16F6a240c309E9Df8316e56306f5361`
  - Deploy tx: `0x35da1e3edb3407fcf7979afafeed64414084870003eedd941506a5d29eb73a76`
  - Source: verified on Sourcify, exact match (creation + runtime), match ID 59588029.
    BscScan mirror verification = one command with a free user API key (see README).
- **Team:** one project, one team (verrya60).

## Agent ID usage description (submission text)

AgentStreak is a daily check-in club built entirely around Agent ID. The official
Agent ID registry (SPACE ID, BNB Chain) is wired into the contract as an immutable
dependency, and the core function — `checkIn()` — is gated on-chain: only an address
holding an Agent ID (`balanceOf > 0`) can check in, join the club, appear on the
leaderboard, or claim any badge. The same gate protects every badge claim.

Each member's identity in the product is their `.ai` name: the web app resolves the
connected address's own Agent ID token (tokenOfOwnerByIndex → tokenURI) and displays
the member by name everywhere — personal panel, public leaderboard, and the X share
card. Daily check-ins build streaks and levels (Rookie → Legend); milestone streaks
of 7/14/21 days unlock free soulbound badge NFTs; the first 100 members can claim a
serial-numbered "Early Agent" badge; invite links bind referrals on-chain so an
inviter and their invitee both earn a Duo Connector badge on the invitee's first
check-in.

The contract holds no funds, has no owner or admin functions, requests no token
approvals, and its only external call is the read-only registry `balanceOf`. Agent ID
is not a cosmetic login here — it is the membership, the identity, and the
progression system of the product.

## Landing / website short text

**AgentStreak — your Agent ID, on a streak.**
Hold a `.ai` Agent ID? Check in every day, keep your flame alive, climb the
leaderboard under your own agent name, and collect free limited soulbound badges:
Early Agent (only 100, numbered), Week Flame, Fortnight Fire, Legend Flame, and Duo
Connector for inviting a fellow agent. No deposits, no approvals — your Agent ID is
the key.

## Traction mechanics — how each feature drives the hackathon metrics

(Growth Award = unique Agent ID addresses interacting + tx count/volume during the
period; Innovation Award requires ≥30 interacting Agent ID addresses + a live product.)

| Mechanic | Unique Agent ID addresses | Transaction count |
|---|---|---|
| Free **Early Agent** badge, capped at 100, serial-numbered | Strong FOMO pull for holders to join early — every claim is a new unique holder address | 1 claim tx per member |
| **Daily check-in + streak** | Members return daily; streak loss aversion keeps them coming | 1 tx per member per day — the core repeat-transaction engine |
| **Streak milestone badges** (7/14/21) | Gives day-1 members a reason to stay for 3+ weeks | +1 claim tx per milestone per member |
| **Public leaderboard by `.ai` name** | Social competition between named agents; being listed requires joining | Indirect: drives check-ins |
| **Live counters** (holders joined, today's check-ins) | Social proof on the landing page converts visitors into members | Indirect |
| **X share card** (name + streak + badges) | Organic reach to other Agent ID holders; every card is an ad with the member's own name on it | Indirect: recruits new members |
| **Referral invite links** | Each member recruits other holders; both sides get the Duo badge | Invitee's first check-in + 2 badge claims per pair |

## Organic plan to ≥30 interacting Agent ID addresses (no fake interactions)

1. **Seed with real holders we know (days 1–2).** Personally invite Agent ID holders
   from the communities we are already active in (agent/NFT circles on X and
   Telegram) with a direct link + the hook "Early Agent badge, only 100, numbered —
   yours is claimable now". Target: first 10 members.
2. **Referral engine (ongoing).** Every member gets a personal invite link
   (`?ref=<address>`). The Duo Connector badge rewards both sides of a successful
   invite, so each happy member is a recruiter. Target: +10 members from invites.
3. **X share cards + hackathon hashtags (ongoing).** Members post their streak card
   with #BinanceWalletHackathon / #AgenticWallet (already built into the share
   button). The user posts one launch thread from their own X account (@46693808a)
   showing the live counters and the Early Agent counter ticking down — real
   scarcity, honestly reported. (Posting is the user's step; the agent does not post
   on the user's behalf.)
4. **Community announcements (days 2–5).** Post the project in BNB Chain / SPACE ID /
   AI-agent community channels (Discord/Telegram/X communities) with the live
   contract link and the Sourcify verification — emphasizing "no deposits, no
   approvals, free badges, contract has no owner".
5. **Streak events (weekly).** Announce milestone moments ("first Legend Flame
   claimed", "50/100 Early badges gone") via the share-card flow to re-activate
   lurkers before the 2026-12-09 deadline.
6. **What we will NOT do:** no mass-created accounts, no wash interactions, no
   incentivized fake check-ins — all are disqualifying under the hackathon rules.
   Every interacting address must be a real Agent ID holder acting on their own.

## Known leftovers / notes

- **GitHub repo — one user step left.** The connector's `create_repository` was tried
  on 2026-11-20 and returned `403 Resource not accessible by integration` (the GitHub
  App cannot create repos in a personal account — same as in earlier projects). All
  files are ready in `~/workspace/agentstreak/`. User step: open
  https://github.com/new → name `agentstreak`, Public, do NOT add README/gitignore →
  Create. Then the agent pushes these files via the connector's `push_files` in one
  call: `contracts/AgentStreak.sol`, `contracts/MockAgentID.sol`,
  `test/AgentStreak.t.sol`, `frontend/index.html`, `foundry.toml`, `README.md`,
  `SUBMISSION.md`, `LICENSE`. (Skip `lib/`, `out/`, `cache/`.)
- An earlier deployment (`0xEF3603Af9b0DfAbbFe78aDbe29d82c5cf3E95875`, tx
  `0x8264eba666f6d4371543f10f798d28ea8a71cc976904122be69c432863f4c2e6`) was created
  with a mistyped registry constructor argument (one dropped character while
  hand-copying the address). It is inert — its gate points at a non-contract address
  so no one can ever check in — it holds nothing, and it is **not** part of the
  submission. The live contract above was redeployed with the argument verified
  byte-for-byte programmatically. Total gas for both deploys: ~0.00034 BNB.
- Live smoke test already done from the deployer wallet (erv.ai): check-in tx
  `0x6d05dfb9618726268c70a49961ed2000282660de463fafaa14d350213764d625`, Early Agent
  badge #1 claimed in tx `0xc450cba5066baabf0c28d0d35a8165df0f3b6211d44673117ded1f420abcc786`.
- The frontend has been code-complete since before deployment and is wired to the
  live address, but it has not yet been clicked through in a real browser with a
  real wallet — do a 2-minute manual pass after hosting.
