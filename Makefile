-include .env

.PHONY: install build test test-unit test-fuzz test-invariant test-fork coverage clean snapshot

install:
	forge install foundry-rs/forge-std --no-commit

build:
	forge build

test-unit:
	forge test --match-contract MyTokenTest -vvv

test-fuzz:
	forge test --match-test "testFuzz" -vvv

test-invariant:
	forge test --match-contract MyTokenInvariantTest -vvv

test-fork:
	forge test --match-contract ForkTest --fork-url $(MAINNET_RPC_URL) -vvv

test:
	forge test -vvv

coverage:
	forge coverage --report lcov
	genhtml lcov.info --output-dir coverage-report

coverage-summary:
	forge coverage --report summary

snapshot:
	forge snapshot

clean:
	forge clean
	rm -rf coverage-report lcov.info

deploy-local:
	forge script script/DeployMyToken.s.sol --fork-url http://localhost:8545 --broadcast

deploy-sepolia:
	forge script script/DeployMyToken.s.sol \
		--rpc-url $(SEPOLIA_RPC_URL) \
		--private-key $(PRIVATE_KEY) \
		--broadcast \
		--verify \
		--etherscan-api-key $(ETHERSCAN_API_KEY)
