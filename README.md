# DeFi Assignment — Foundry AMM & Lending

## Project Structure

```
ass2/
├── src/
│   ├── AMM.sol
│   ├── LPToken.sol
│   ├── LendingPool.sol
│   ├── MockERC20.sol
│   ├── MockPriceOracle.sol
│   ├── TokenA.sol
│   ├── TokenB.sol
│   ├── MyToken.sol
│   └── interfaces/
│       └── IERC20.sol
├── test/
│   ├── AMM.t.sol
│   ├── LendingPool.t.sol
│   ├── MyToken.t.sol
│   ├── MyToken.invariant.t.sol
│   └── ForkTest.t.sol
├── script/
│   └── DeployMyToken.s.sol
├── .github/
│   └── workflows/
│       └── test.yml
├── foundry.toml
├── Makefile
├── .env.example
└── README.md
```

## Setup

```bash
# Install Foundry
curl -L https://foundry.paradigm.xyz | bash
foundryup

# Install dependencies
forge install foundry-rs/forge-std --no-commit

# Copy environment template
cp .env.example .env
# Edit .env with RPC URLs and keys

# Build contracts
forge build
```

## Running Tests

```bash
# All tests
forge test -vvv

# AMM tests only
forge test --match-contract AMMTest -vvv

# Lending pool tests only
forge test --match-contract LendingPoolTest -vvv

# Unit and fuzz tests for ERC20
forge test --match-contract MyTokenTest -vvv

# Invariant tests only
forge test --match-contract MyTokenInvariantTest -vvv

# Fork tests (requires MAINNET_RPC_URL in .env)
forge test --match-contract ForkTest --fork-url $MAINNET_RPC_URL -vvv

# Coverage summary
forge coverage --report summary
```

## Continuous Integration

The repository includes a GitHub Actions workflow at `.github/workflows/test.yml`.
It installs Foundry, compiles contracts, runs all tests with a gas report, generates coverage, and runs Slither analysis.

## New Contracts

- `src/AMM.sol`: Constant-product AMM with `addLiquidity`, `removeLiquidity`, `swap`, fee handling, LP token minting, and slippage protection.
- `src/LPToken.sol`: LP token for AMM liquidity providers.
- `src/TokenA.sol` and `src/TokenB.sol`: Minimal ERC-20 tokens for AMM and lending tests.
- `src/LendingPool.sol`: Basic lending pool with deposit, borrow, repay, withdraw, liquidation, and linear interest accrual.
- `src/MockPriceOracle.sol`: Simple price feed simulation for lending health checks and liquidation.

## Notes

- `forge test --gas-report` produces gas usage details for all operations.
- `forge coverage --report summary` shows coverage metrics for contract files.
- The project is structured to match Foundry conventions with `src/`, `test/`, and `script/` directories.

---

## Part 1 Explanation: Fuzz Testing vs Unit Testing

### Unit Testing

Unit tests verify **specific, hand-crafted scenarios** with known inputs and expected outputs. Each test is deterministic — you decide exactly what to check. In this project, unit tests cover:

- **Happy path behavior**: `test_transfer_basic` confirms that after a transfer, sender's balance decreases and receiver's increases by the correct amount.
- **Boundary conditions**: `test_transfer_fullBalance` checks the edge case of transferring an entire balance.
- **Revert conditions**: `test_mint_revertsOnZeroAddress` ensures the contract rejects invalid inputs with the right custom error.
- **Event emission**: `test_approve_emitsEvent` verifies the `Approval` event is emitted with correct parameters.

Unit tests are the foundation of a test suite. They are fast, readable, and document intent clearly. They are best used when you know exactly which cases matter — known edge cases, known error paths, and protocol-specific invariants you can articulate precisely.

**When to use unit tests**: For all critical paths, for every error condition, for verifying event emissions, and as documentation of intended behavior.

### Fuzz Testing

Fuzz tests replace fixed inputs with randomly generated ones. Foundry runs the test hundreds or thousands of times with different inputs, attempting to find a case that breaks an assertion. In this project:

- `testFuzz_transfer(address to, uint256 amount)` lets Foundry pick arbitrary recipients and amounts (bounded within valid ranges). It confirms the accounting identities hold for any valid input — not just a few chosen examples.
- `testFuzz_transferFrom` exercises the four-variable interaction of spender, from, to, and amount together, uncovering off-by-one errors or allowance miscalculations that hand-picked values might miss.

Fuzz testing is powerful because it explores the input space you didn't think to check. A unit test says "this works for 1000 tokens." A fuzz test says "we tried 1000 random amounts across 1000 runs and it always held." Fuzz tests are especially valuable for arithmetic operations, access control checks, and state transitions where subtle edge cases exist.

**When to use fuzz tests**: For any function with numeric inputs where invariants should hold across the full valid range — token amounts, timestamps, indices, ratios. Also valuable for multi-parameter functions where parameter interactions are hard to enumerate manually.

### The Right Balance

Unit tests and fuzz tests are **complementary, not competing**. Unit tests ensure correctness for known cases and serve as documentation; fuzz tests provide confidence that correctness holds beyond what you imagined. A mature test suite uses both: unit tests for precision and clarity, fuzz tests for breadth and discovery. Invariant tests then sit above both — instead of testing inputs, they test properties of the system across any sequence of arbitrary operations.

---

## Part 2 Explanation: vm.createSelectFork and vm.rollFork

### vm.createSelectFork

`vm.createSelectFork(rpcUrl, blockNumber)` creates a local copy of the blockchain state at a specific block and immediately activates it. All subsequent contract calls read from and write to this forked state, not actual mainnet. The return value is a fork ID you can use later with `vm.selectFork` to switch between multiple forks.

```solidity
mainnetFork = vm.createSelectFork(vm.envString("MAINNET_RPC_URL"), 19_000_000);
```

After this line, `block.number` is `19_000_000`, and calls to the USDC contract return its real state at that block.

### vm.rollFork

`vm.rollFork(blockNumber)` advances (or rewinds) the active fork to a different block number without creating a new fork. This is useful for testing how state changed over time — for example, comparing a protocol's TVL before and after a specific event.

```solidity
vm.rollFork(FORK_BLOCK + 1000);  // jump forward 1000 blocks
vm.rollFork(FORK_BLOCK);          // rewind back
```

### vm.selectFork

`vm.selectFork(forkId)` switches the active chain context to a previously created fork. This allows tests that compare state across different points in time, or even across different networks, within a single test function.

### Benefits of Fork Testing

- **Real protocol interactions**: Tests run against actual deployed contracts with their real state, AMM liquidity, and existing balances. No mocking required.
- **Regression detection**: If an upgrade or governance action changed a protocol, fork tests at different block numbers can detect the behavioral difference.
- **Integration confidence**: Verifies your contract interacts correctly with external protocols before deployment, with the actual bytecode you'll be calling.

### Limitations of Fork Testing

- **RPC dependency**: Tests require a live Ethereum node (Alchemy, Infura, etc.). They fail if the RPC is down or rate-limited, making CI pipelines fragile.
- **Speed**: Fetching state from a remote node is orders of magnitude slower than local tests. Each storage slot access may trigger an RPC call.
- **State drift**: Mainnet state changes every block. A fork test pinned to a block will eventually test against stale assumptions (e.g., a whale address may have moved funds). Tests must be pinned to a specific block to remain deterministic.
- **No secret state**: Fork tests can only read publicly accessible state. Internal mappings in unverified contracts may be opaque.
