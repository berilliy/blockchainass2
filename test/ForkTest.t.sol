// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";

interface IERC20 {
    function totalSupply() external view returns (uint256);
    function balanceOf(address account) external view returns (uint256);
    function transfer(address to, uint256 amount) external returns (bool);
    function approve(address spender, uint256 amount) external returns (bool);
    function decimals() external view returns (uint8);
    function symbol() external view returns (string memory);
}

interface IUniswapV2Router02 {
    function swapExactETHForTokens(
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external payable returns (uint256[] memory amounts);

    function swapExactTokensForTokens(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external returns (uint256[] memory amounts);

    function getAmountsOut(uint256 amountIn, address[] calldata path)
        external
        view
        returns (uint256[] memory amounts);

    function WETH() external pure returns (address);
}

interface IUniswapV2Factory {
    function getPair(address tokenA, address tokenB) external view returns (address pair);
}

contract ForkTest is Test {
    address constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address constant WETH = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    address constant DAI = 0x6B175474E89094C44Da98b954EedeAC495271d0F;
    address constant UNISWAP_V2_ROUTER = 0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D;
    address constant UNISWAP_V2_FACTORY = 0x5C69bEe701ef814a2B6a3EDD4B1652CB9cc5aA6f;

    uint256 mainnetFork;
    uint256 FORK_BLOCK = 19_000_000;

    function setUp() public {
        mainnetFork = vm.createSelectFork(vm.envString("MAINNET_RPC_URL"), FORK_BLOCK);
    }

    function test_fork_usdcTotalSupply() public view {
        IERC20 usdc = IERC20(USDC);

        uint256 supply = usdc.totalSupply();
        uint8 dec = usdc.decimals();

        assertGt(supply, 0, "USDC total supply should be greater than zero");
        assertEq(dec, 6, "USDC decimals should be 6");

        uint256 supplyInUSD = supply / (10 ** dec);
        assertGt(supplyInUSD, 1_000_000_000, "USDC supply should exceed 1 billion");

        console.log("USDC Total Supply (raw):", supply);
        console.log("USDC Total Supply (USD):", supplyInUSD);
        console.log("USDC Symbol:", usdc.symbol());
    }

    function test_fork_usdcContractIsReal() public view {
        uint256 size;
        address usdc = USDC;
        assembly {
            size := extcodesize(usdc)
        }
        assertGt(size, 0, "USDC must have contract code at this address");
    }

    function test_fork_usdcSupplyAtSpecificBlock() public {
        uint256 supplyAtBlock = IERC20(USDC).totalSupply();
        console.log("USDC supply at block", FORK_BLOCK, ":", supplyAtBlock);

        vm.rollFork(FORK_BLOCK + 1000);

        uint256 supplyLater = IERC20(USDC).totalSupply();
        console.log("USDC supply 1000 blocks later:", supplyLater);

        assertGt(supplyLater, 0);
    }

    function test_fork_uniswapV2_swapETHForUSDC() public {
        address trader = makeAddr("trader");
        vm.deal(trader, 10 ether);

        IUniswapV2Router02 router = IUniswapV2Router02(UNISWAP_V2_ROUTER);

        address[] memory path = new address[](2);
        path[0] = router.WETH();
        path[1] = USDC;

        uint256[] memory amountsOut = router.getAmountsOut(1 ether, path);
        uint256 expectedUsdc = amountsOut[1];
        console.log("Expected USDC for 1 ETH:", expectedUsdc);

        uint256 amountOutMin = (expectedUsdc * 95) / 100;

        vm.prank(trader);
        uint256[] memory amounts = router.swapExactETHForTokens{value: 1 ether}(
            amountOutMin,
            path,
            trader,
            block.timestamp + 300
        );

        uint256 usdcReceived = IERC20(USDC).balanceOf(trader);
        assertEq(usdcReceived, amounts[1], "Balance should match swap output");
        assertGe(usdcReceived, amountOutMin, "Received less than minimum");

        console.log("USDC received:", usdcReceived);
        console.log("ETH remaining:", trader.balance);
    }

    function test_fork_uniswapV2_swapUSDCForDAI() public {
        address whale = 0x47ac0Fb4F2D84898e4D9E7b4DaB3C24507a6D503;
        uint256 swapAmount = 100_000 * 1e6;

        assertGe(
            IERC20(USDC).balanceOf(whale),
            swapAmount,
            "Whale must have enough USDC"
        );

        IUniswapV2Router02 router = IUniswapV2Router02(UNISWAP_V2_ROUTER);

        address[] memory path = new address[](3);
        path[0] = USDC;
        path[1] = router.WETH();
        path[2] = DAI;

        uint256[] memory amountsOut = router.getAmountsOut(swapAmount, path);
        uint256 expectedDai = amountsOut[2];
        uint256 amountOutMin = (expectedDai * 95) / 100;

        vm.startPrank(whale);
        IERC20(USDC).approve(address(router), swapAmount);
        router.swapExactTokensForTokens(
            swapAmount,
            amountOutMin,
            path,
            whale,
            block.timestamp + 300
        );
        vm.stopPrank();

        uint256 daiReceived = IERC20(DAI).balanceOf(whale);
        assertGe(daiReceived, amountOutMin, "DAI received below minimum");
        console.log("DAI received for 100k USDC:", daiReceived);
    }

    function test_fork_uniswapV2_pairExists() public view {
        IUniswapV2Factory factory = IUniswapV2Factory(UNISWAP_V2_FACTORY);
        address pair = factory.getPair(WETH, USDC);
        assertNotEq(pair, address(0), "WETH/USDC pair must exist");
        console.log("WETH/USDC pair address:", pair);
    }

    function test_fork_rollFork_demonstratesTimeTravel() public {
        uint256 supplyAtStart = IERC20(USDC).totalSupply();
        uint256 blockAtStart = block.number;
        console.log("Block:", blockAtStart, "USDC supply:", supplyAtStart);

        vm.rollFork(FORK_BLOCK + 500);

        uint256 blockMid = block.number;
        uint256 supplyMid = IERC20(USDC).totalSupply();
        console.log("Block:", blockMid, "USDC supply:", supplyMid);

        assertEq(blockMid, FORK_BLOCK + 500, "Block should have advanced");

        vm.rollFork(FORK_BLOCK);

        assertEq(block.number, FORK_BLOCK, "Should be back at fork block");
    }

    function test_fork_selectFork_switchesForks() public {
        uint256 fork1 = vm.createFork(vm.envString("MAINNET_RPC_URL"), FORK_BLOCK);
        uint256 fork2 = vm.createFork(vm.envString("MAINNET_RPC_URL"), FORK_BLOCK + 10_000);

        vm.selectFork(fork1);
        uint256 block1 = block.number;
        uint256 supply1 = IERC20(USDC).totalSupply();

        vm.selectFork(fork2);
        uint256 block2 = block.number;
        uint256 supply2 = IERC20(USDC).totalSupply();

        console.log("Fork1 block:", block1, "supply:", supply1);
        console.log("Fork2 block:", block2, "supply:", supply2);

        assertEq(block1, FORK_BLOCK);
        assertEq(block2, FORK_BLOCK + 10_000);
    }
}
