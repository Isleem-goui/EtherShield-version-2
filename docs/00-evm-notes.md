# EVM Notes — EtherShield M1 Quick Reference

> Short, exam-friendly notes on EVM basics, gas, storage, transactions, msg.sender vs tx.origin, events, and signatures.
> The contracts in `src/basics/` illustrate each section. Commands are single lines and work in PowerShell and Bash.

---

## 1. The EVM in One Paragraph

The **Ethereum Virtual Machine** is a sandboxed, stack-based, deterministic virtual machine that every full node runs identically. It executes **bytecode** (compiled from Solidity). The stack holds up to 1 024 × 256-bit values. Every opcode has a base gas cost. For some of them the price also depends on the state: `SLOAD`, `SSTORE` and `CALL` cost more on the first access of a transaction ("cold") than on the next ones ("warm"), and memory gets more expensive as it grows. Execution stops on `STOP`, `RETURN`, `REVERT`, or gas exhaustion.

---

## 2. Gas

```
total cost (wei) = gasUsed × (base fee + priority fee)      (EIP-1559)
```

- **Base fee**: set by the protocol for each block, and burned.
- **Priority fee** (tip): goes to the validator. A higher tip usually means an earlier place in the block, which is what front-running exploits.

| Concept | Detail |
|---------|--------|
| `gasLimit` | Max gas the sender is willing to spend |
| Unused gas | Refunded to sender (also after a `REVERT`) |
| Out-of-gas | Reverts, and all the gas provided is lost |

### Key opcode costs

| Opcode | Gas | Note |
|--------|-----|------|
| `ADD` / `MUL` | 3 / 5 | Arithmetic |
| `MLOAD`, `MSTORE` | 3 | Plus the cost of growing memory |
| `CALLDATALOAD` | 3 | Read 32 bytes of calldata |
| `SLOAD` | 100 warm / 2 100 cold | Storage read |
| `SSTORE` | 5 000 cold update / 22 100 cold 0 → non-zero | Only 100 if the slot was already changed in this transaction |
| `LOG3` (Transfer) | 1 756 | 375 + 3 topics × 375 + 32 bytes × 8 |
| `CALL` | 100 warm / 2 600 cold | More if it sends ETH (+9 000) |

> **#1 optimization**: cache a storage variable in a local variable before a loop (`GasLab`, lesson 1).

---

## 3. Storage vs Memory vs Calldata

| | Storage | Memory | Calldata |
|-|---------|--------|----------|
| Read cost | 100–2 100 gas | 3 gas per word | 3 gas per word |
| Write cost | 100–22 100 gas | 3 gas per word | read-only |
| Persists | ✅ yes | ❌ per-call | ❌ per-call |

A word is 32 bytes. Calldata is cheap to read, but the sender pays to send it: 4 gas per zero byte and 16 gas per non-zero byte.

### Storage slot layout

Variables are packed into 32-byte slots in declaration order:

```solidity
uint256 a;        // slot 0 — full slot
address b;        // slot 1 — 20 bytes
bool    c;        // slot 1 — 1 byte (packed with b, 11 bytes free)
uint256 d;        // slot 2
mapping(k=>v) m;  // slot 3 — base only; value at keccak256(k ++ 3)
```

Inspect live:
```bash
cast storage <ADDRESS> <SLOT> --rpc-url http://127.0.0.1:8545
```

> `private` only hides a variable from other contracts. Anyone can read its slot this way: never store a secret on-chain.

---

## 4. Transactions

| Field | Purpose |
|-------|---------|
| `from` | Sender (derived from the signature) |
| `to` | Recipient; empty for contract creation |
| `value` | ETH in wei |
| `data` | ABI-encoded selector + args (calldata) |
| `nonce` | Sequence number — the same transaction cannot be played twice |
| `chainId` | Blockchain it was signed for — cannot be replayed on another one |
| `gasLimit` | Max gas |
| `maxFeePerGas`, `maxPriorityFeePerGas` | Max price per gas, and tip |

```
sign tx → broadcast → mempool (public!) → validator includes it in a block
        → receipt: status (0=fail, 1=ok), gasUsed, logs
```

```bash
cast tx <HASH> --rpc-url http://127.0.0.1:8545
cast receipt <HASH> --rpc-url http://127.0.0.1:8545
```

---

## 5. `msg.sender` vs `tx.origin`

| | `msg.sender` | `tx.origin` |
|-|-------------|-------------|
| Value | Immediate caller | Account that signed the transaction |
| Through a contract | Calling contract's address | Still the original account |
| Safe for auth? | ✅ Always use this | ❌ Never — phishing attack vector |

```
// tx.origin auth bypass:
// Attacker tricks owner → AttackerContract → Victim
// tx.origin == owner ✅  BUT  msg.sender == AttackerContract
```

---

## 6. Events

```solidity
event Transfer(address indexed from, address indexed to, uint256 amount);
//             ^—— topic 1          ^—— topic 2          ^—— data
```

- **Topic 0** = `keccak256("Transfer(address,address,uint256)")` (always present, unless `anonymous`)
- **Indexed** params → topics (fast filter, max 3 per event)
- **Non-indexed** params → `data` field (ABI-encoded)
- Contracts **cannot** read their own past events on-chain

```bash
cast logs "Transfer(address indexed,address indexed,uint256)" --from-block 0 --address <ADDRESS> --rpc-url http://127.0.0.1:8545
```

---

## 7. ECDSA Signatures

### Sign → Verify

```
Off-chain:
  hash    = keccak256(message)
  ethHash = keccak256("\x19Ethereum Signed Message:\n32" ++ hash)
  (v,r,s) = sign(privateKey, ethHash)

On-chain:
  recovered = ecrecover(ethHash, v, r, s)
  require(recovered != address(0) && recovered == expectedSigner)
```

`ecrecover` does not revert on an invalid signature: it returns `address(0)`. If `expectedSigner` is ever `address(0)`, **any** fake signature is accepted. OpenZeppelin's `ECDSA.recover()` reverts instead.

`expectedSigner` must come from the contract, never from the caller: a valid signature only proves that *somebody* signed.

### Malleability

Raw `ecrecover` accepts two signatures for the same message: `(v, r, s)` and `(v', r, n - s)`. An attacker can compute the second one without the private key. **Fix**: enforce `s <= n/2` (OZ `ECDSA.recover()` does this), and never use the signature itself as a unique identifier.

### Replay protection

What the signed message must contain, and the replay it prevents:

| Field | Prevents |
|-------|----------|
| `nonce` | Using the same signature twice |
| `deadline` | Using it much later |
| `address(this)` | Using it on another contract |
| `block.chainid` | Using it on another blockchain |

EIP-712 puts the contract and the chain in a **domain separator** (`SecureSignatureReplay`). The other way to refuse a second use is to remember the hashes already seen (`Signatures`):

```solidity
mapping(bytes32 => bool) public usedHashes;
// Before: if (usedHashes[hash]) revert AlreadyUsed();
// After:  usedHashes[hash] = true;
```

---

## 8. Forge Cheatcode Quick Reference

| Cheatcode | Purpose |
|-----------|---------|
| `makeAddr("label")` | Deterministic fake address |
| `vm.prank(addr)` | Next call's `msg.sender = addr` |
| `vm.prank(addr, addr)` | Also sets `tx.origin` |
| `vm.startPrank` / `vm.stopPrank` | Sustained prank |
| `vm.deal(addr, amount)` | Set ETH balance |
| `vm.warp(timestamp)` | Change `block.timestamp` |
| `vm.chainId(id)` | Change `block.chainid` |
| `vm.expectRevert(err)` | Assert next call reverts |
| `vm.expectEmit(t1,t2,t3,data)` | Assert next call emits event |
| `vm.sign(key, ethHash)` | Sign and get (v, r, s) |
| `vm.addr(key)` | Address from private key |
| `hoax(addr, amount)` | deal + prank |
| `bound(x, min, max)` | Clamp fuzz input |
