// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./interfaces/IERC20.sol";
import "./MockPriceOracle.sol";

contract LendingPool {
    IERC20 public immutable collateralToken;
    IERC20 public immutable borrowToken;
    MockPriceOracle public immutable priceOracle;

    uint256 public constant COLLATERAL_FACTOR = 75;
    uint256 public constant LIQUIDATION_BONUS = 105;
    uint256 public constant RATE_PRECISION = 1e18;
    uint256 public constant ANNUAL_INTEREST_RATE = 5e16;
    uint256 public constant SECONDS_PER_YEAR = 31536000;

    struct Position {
        uint256 collateral;
        uint256 debtPrincipal;
        uint256 lastUpdate;
    }

    mapping(address => Position) public positions;

    event Deposit(address indexed user, uint256 amount, uint256 collateralBalance);
    event Borrow(address indexed user, uint256 amount, uint256 totalDebt);
    event Repay(address indexed user, uint256 amount, uint256 remainingDebt);
    event Withdraw(address indexed user, uint256 amount, uint256 collateralBalance);
    event Liquidate(address indexed liquidator, address indexed user, uint256 amountRepaid, uint256 collateralSeized, uint256 remainingDebt);

    error ZeroAmount();
    error InsufficientLiquidity();
    error InsufficientCollateral();
    error HealthFactorTooLow();
    error NotEnoughDebt();

    constructor(IERC20 collateralToken_, IERC20 borrowToken_, MockPriceOracle priceOracle_) {
        collateralToken = collateralToken_;
        borrowToken = borrowToken_;
        priceOracle = priceOracle_;
    }

    function deposit(uint256 amount) external {
        if (amount == 0) revert ZeroAmount();
        Position storage position = positions[msg.sender];
        position.collateral += amount;
        if (position.lastUpdate == 0) {
            position.lastUpdate = block.timestamp;
        }
        collateralToken.transferFrom(msg.sender, address(this), amount);
        emit Deposit(msg.sender, amount, position.collateral);
    }

    function borrow(uint256 amount) external {
        if (amount == 0) revert ZeroAmount();
        Position storage position = positions[msg.sender];
        uint256 newDebt = accruedDebt(position) + amount;
        uint256 collateralVal = collateralValue(position.collateral);
        uint256 maxDebt = (collateralVal * COLLATERAL_FACTOR) / 100;
        if (newDebt > maxDebt) revert InsufficientCollateral();
        position.debtPrincipal = newDebt;
        position.lastUpdate = block.timestamp;
        borrowToken.transfer(msg.sender, amount);
        emit Borrow(msg.sender, amount, position.debtPrincipal);
    }

    function repay(uint256 amount) external {
        if (amount == 0) revert ZeroAmount();
        Position storage position = positions[msg.sender];
        uint256 debt = accruedDebt(position);
        if (debt == 0) revert NotEnoughDebt();
        borrowToken.transferFrom(msg.sender, address(this), amount);
        uint256 payment = amount > debt ? debt : amount;
        position.debtPrincipal = debt - payment;
        position.lastUpdate = block.timestamp;
        if (amount > payment) {
            borrowToken.transfer(msg.sender, amount - payment);
        }
        emit Repay(msg.sender, payment, position.debtPrincipal);
    }

    function withdraw(uint256 amount) external {
        if (amount == 0) revert ZeroAmount();
        Position storage position = positions[msg.sender];
        if (position.collateral < amount) revert InsufficientCollateral();
        uint256 debt = accruedDebt(position);
        uint256 newCollateral = position.collateral - amount;
        if (debt > 0) {
            uint256 collateralValueAfter = collateralValue(newCollateral);
            uint256 maxDebt = (collateralValueAfter * COLLATERAL_FACTOR) / 100;
            if (debt > maxDebt) revert HealthFactorTooLow();
        }
        position.collateral = newCollateral;
        position.lastUpdate = block.timestamp;
        collateralToken.transfer(msg.sender, amount);
        emit Withdraw(msg.sender, amount, position.collateral);
    }

    function liquidate(address user, uint256 amount) external {
        if (amount == 0) revert ZeroAmount();
        Position storage position = positions[user];
        uint256 debt = accruedDebt(position);
        if (debt == 0) revert NotEnoughDebt();
        uint256 collateralVal = collateralValue(position.collateral);
        uint256 maxDebt = (collateralVal * COLLATERAL_FACTOR) / 100;
        if (debt <= maxDebt) revert HealthFactorTooLow();

        uint256 payment = amount > debt ? debt : amount;
        borrowToken.transferFrom(msg.sender, address(this), payment);

        uint256 price = priceOracle.getPrice();
        uint256 collateralToSeize = (payment * RATE_PRECISION) / price;
        collateralToSeize = (collateralToSeize * LIQUIDATION_BONUS) / 100;
        if (collateralToSeize > position.collateral) {
            collateralToSeize = position.collateral;
        }

        position.debtPrincipal = debt - payment;
        position.collateral -= collateralToSeize;
        position.lastUpdate = block.timestamp;

        collateralToken.transfer(msg.sender, collateralToSeize);
        emit Liquidate(msg.sender, user, payment, collateralToSeize, position.debtPrincipal);
    }

    function getHealthFactor(address user) public view returns (uint256) {
        Position storage position = positions[user];
        uint256 debt = accruedDebt(position);
        if (debt == 0) {
            return type(uint256).max;
        }
        uint256 collateralVal = collateralValue(position.collateral);
        return (collateralVal * COLLATERAL_FACTOR * RATE_PRECISION) / 100 / debt;
    }

    function getAccruedDebt(address user) public view returns (uint256) {
        return accruedDebt(positions[user]);
    }

    function getPosition(address user)
        external
        view
        returns (
            uint256 collateral,
            uint256 debtPrincipal,
            uint256 lastUpdate
        )
    {
        Position storage position = positions[user];
        return (position.collateral, position.debtPrincipal, position.lastUpdate);
    }

    function collateralValue(uint256 collateralAmount) public view returns (uint256) {
        return (collateralAmount * priceOracle.getPrice()) / RATE_PRECISION;
    }

    function accruedDebt(Position storage position) internal view returns (uint256) {
        if (position.debtPrincipal == 0) {
            return 0;
        }
        uint256 delta = block.timestamp - position.lastUpdate;
        uint256 interest = (position.debtPrincipal * ANNUAL_INTEREST_RATE * delta) / SECONDS_PER_YEAR / RATE_PRECISION;
        return position.debtPrincipal + interest;
    }
}
