// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./interfaces/IERC20.sol";
import "./LPToken.sol";

contract AMM {
    IERC20 public immutable tokenA;
    IERC20 public immutable tokenB;
    LPToken public immutable lpToken;

    uint256 public constant FEE_NUM = 997;
    uint256 public constant FEE_DEN = 1000;

    event LiquidityAdded(address indexed provider, uint256 amountA, uint256 amountB, uint256 lpMinted);
    event LiquidityRemoved(address indexed provider, uint256 amountA, uint256 amountB, uint256 lpBurned);
    event Swap(address indexed trader, address indexed tokenIn, uint256 amountIn, address indexed tokenOut, uint256 amountOut);

    error ZeroAmount();
    error InvalidToken();
    error InsufficientOutputAmount();
    error InsufficientLiquidityMinted();
    error RatioMismatch();

    constructor(address _tokenA, address _tokenB, string memory name, string memory symbol) {
        require(_tokenA != address(0) && _tokenB != address(0), "AMM: zero token address");
        require(_tokenA != _tokenB, "AMM: duplicate tokens");

        tokenA = IERC20(_tokenA);
        tokenB = IERC20(_tokenB);
        lpToken = new LPToken(name, symbol);
    }

    function addLiquidity(uint256 amountA, uint256 amountB, uint256 minLp) external returns (uint256 liquidity) {
        if (amountA == 0 || amountB == 0) revert ZeroAmount();

        (uint256 reserveA, uint256 reserveB) = getReserves();
        tokenA.transferFrom(msg.sender, address(this), amountA);
        tokenB.transferFrom(msg.sender, address(this), amountB);

        if (reserveA == 0 && reserveB == 0) {
            liquidity = sqrt(amountA * amountB);
        } else {
            if (amountA * reserveB != amountB * reserveA) revert RatioMismatch();
            uint256 totalSupply = lpToken.totalSupply();
            liquidity = (amountA * totalSupply) / reserveA;
        }

        if (liquidity == 0) revert InsufficientLiquidityMinted();
        if (liquidity < minLp) revert InsufficientOutputAmount();

        lpToken.mint(msg.sender, liquidity);
        emit LiquidityAdded(msg.sender, amountA, amountB, liquidity);
    }

    function removeLiquidity(uint256 lpAmount, uint256 minAmountA, uint256 minAmountB)
        external
        returns (uint256 amountA, uint256 amountB)
    {
        if (lpAmount == 0) revert ZeroAmount();

        uint256 totalSupply = lpToken.totalSupply();
        (uint256 reserveA, uint256 reserveB) = getReserves();

        amountA = (lpAmount * reserveA) / totalSupply;
        amountB = (lpAmount * reserveB) / totalSupply;

        if (amountA < minAmountA || amountB < minAmountB) revert InsufficientOutputAmount();

        lpToken.burn(msg.sender, lpAmount);
        tokenA.transfer(msg.sender, amountA);
        tokenB.transfer(msg.sender, amountB);

        emit LiquidityRemoved(msg.sender, amountA, amountB, lpAmount);
    }

    function swap(address tokenIn, uint256 amountIn, uint256 minAmountOut)
        external
        returns (uint256 amountOut)
    {
        if (amountIn == 0) revert ZeroAmount();

        bool isAIn = tokenIn == address(tokenA);
        if (!isAIn && tokenIn != address(tokenB)) revert InvalidToken();

        (uint256 reserveA, uint256 reserveB) = getReserves();
        uint256 reserveIn = isAIn ? reserveA : reserveB;
        uint256 reserveOut = isAIn ? reserveB : reserveA;

        amountOut = getAmountOut(amountIn, reserveIn, reserveOut);
        if (amountOut == 0 || amountOut < minAmountOut) revert InsufficientOutputAmount();

        IERC20(tokenIn).transferFrom(msg.sender, address(this), amountIn);
        IERC20(isAIn ? address(tokenB) : address(tokenA)).transfer(msg.sender, amountOut);

        emit Swap(msg.sender, tokenIn, amountIn, isAIn ? address(tokenB) : address(tokenA), amountOut);
    }

    function getAmountOut(uint256 amountIn, uint256 reserveIn, uint256 reserveOut)
        public
        pure
        returns (uint256)
    {
        if (amountIn == 0 || reserveIn == 0 || reserveOut == 0) return 0;
        uint256 amountInWithFee = amountIn * FEE_NUM;
        uint256 numerator = amountInWithFee * reserveOut;
        uint256 denominator = (reserveIn * FEE_DEN) + amountInWithFee;
        return numerator / denominator;
    }

    function getReserves() public view returns (uint256 reserveA, uint256 reserveB) {
        reserveA = tokenA.balanceOf(address(this));
        reserveB = tokenB.balanceOf(address(this));
    }

    function sqrt(uint256 y) internal pure returns (uint256 z) {
        if (y == 0) return 0;
        uint256 x = y;
        z = (x + 1) / 2;
        while (z < x) {
            x = z;
            z = (y / z + z) / 2;
        }
    }
}
