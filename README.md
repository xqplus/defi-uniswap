# DeFi Uniswap

**tab of contents**

- [Uniswap V2](#uniswap-v2)
  - [Overview](#overview)
  - [Swap](#swap)
  - [Create Pool](#create-pool)
  - [Add Liquidity](#add-liquidity)
  - [Remove Liquidity](#remove-liquidity)
  - [Flash Swap](#flash-swap)

## Uniswap V2

Official repos:

- [v2-core](https://github.com/Uniswap/v2-core)
- [v2-periphery](https://github.com/Uniswap/v2-periphery)

### Overview

```
AMM: X * Y = L^2
```

There are three important contracts in uniswap v2 protocol:

- Factory: A simple contract used to deploys the pair contracts.
- Router: An intermediate contract between the user and the pair contracts, main job is to safely add/remove liquidity from the pair contracts and also safely swap tokens with the pair contracts.
- Pair: A contract that holds a pair of ERC20 tokens, and allows users to add or remove liquidity and the traders to swap the ERC20 tokens locked inside it.

### Swap

**swap without fee**
```
Alice swaps dx for dy
Find dy:

    Before swap: x0 * y0 = L^2
    After swap: (x0 + dx) * (y0 - dy) = L^2
    => x0 * y0 = (x0 + dx) * (y0 - dy)

dy without fee:

    dy = (y0 * dx) / (x0 + dx)
```

**swap with fee**
```
Alice swaps dx for dy
Swap fee charged on token in:

    0 <= f <= 1
    swap fee = f * dx

dy with fee:

    dy = (y0 * dx * (1 - f)) / (x0 + dx * (1 - f))
```

**spot price (mid price)**
```
spot price = current price = y0 / x0 = sport price of token X in terms of token Y
execution price = tokens received / sent
                = -dy / dx
dy = y0 * dx / (x0 + dx) => -dy / dx = -y0 / x0 + dx
=> dx -> 0, -dy / dx -> -y0 / x0
=> dy / dx ~ y0 / x0 for small dx
```

**slippage**

Difference between the price you expect to receive vs what you actually received

Example:
```
Before swap:
    
    amount in 2000 DAI
    calculated amount out 1 ETH
    price of ETH = 2000 DAI / 1 ETH

After swap:

    amount sent 2000 DAI
    amount received 0.99 ETH
    price of ETH = 2000 DAI / 0.99 ETH = 2020 DAI
```

Cause of slippage: Market movement
![cause of slippage demonstration](/images/v2/slippage-desc.png)

### Create Pool

Use CREATE2 to create pair contract in UniswapV2Factory
```solidity
// a part of CREATE2:
assembly {
    // 32: skip 4 bytes that stores data length
    pair := create2(0, add(bytecode, 32), mload(bytecode), salt)
}

// a part of getAddress:
bytes32 hash = keccak256(
    abi.encodePacked(
        bytes1(0xff),
        factory,
        keccak256(abi.encodePacked(token0, token1)),
        keccak256(abi.encodePacked(type(UniswapV2Pair).creationCode))
    )
);
pair = address(uint160(uint256(hash)));
```

### Add Liquidity

**mint pool shares:**
```
T = Total shares
S = Shares to mint
L0 = Value of pool before
L1 = Value of pool after

Mint shares proportional to increase of L0 to L1:
    
    (T + s) / T = L1 / L0

Solve for s:
    
    s = (L1 - L0) * T / L0
```

**burn pool shares:**
```
T = Total shares
S = Shares to mint
L0 = Value of pool before
L1 = Value of pool after

Decrease L0 to L1 proportional to decrease of shares:

    (T - s) / T = L1 / L0

Solve for L0 - L1

    L0 - L1 = s * L0 / T
```

**add liquidity:**
```
How many dx and dy to add ?
Price after add liquidity = Price before:

    y0 / x0 = (y0 + dy) / (x0 + dx) => y0 / x0 = dy / dx
```

**pool shares:**
```
How many shares to mint ?
s = shares to mint
T = total shares
L1 = liquidity after
L0 = liquidity before

    s = (L1 - L0) * T / L0
    => (L1 - L0) / L0 = dx / x0 = dy / y0
    => s = dx * T / x0 = dy * T / y0
```

### Remove Liquidity

**remove liquidity**
```math
How many dx and dy to withdraw ?
s = shares to burn
T = total shares
L0 = liquidity before
L1 = liquidity after

    L0 - L1 = s * L0 / T
    y0 / x0 = (y0 - dy) / (x0 - dx) => y0 / x0 = dy / dx
    L = sqrt(x * y)
    => (L0 - L1) / L0 = dx / x0 = dy / y0 = s / T
    => dx = x0 * s / T
    => dy = y0 * s / T
```

### Flash Swap

**flash swap fee**
```math
borrow dx0
repay dx1 = dx0 + fee
x0 = reserve before

flash swap fee equation

    x0 - dx0 + 0.997 * dx1 >= x0

flash swap fee

    fee = 3 / 997 * dx0
```

### Twap

**Uniswap V2 TWAP**

TWAP: time weighted average price

$p_i =$ Price of token x in terms of token y between time $t_i \leq t < t_{i+1}$

$\Delta t_i = t_{i+1} - t_i$

TWAP from $t_0$ to $t_n$

$$
\frac{\Delta t_0}{t_n - t_0}p_0 + \frac{\Delta t_1}{t_n - t_0}p_1 + ... + \frac{\Delta t_{n-1}}{t_n - t_0}p_{n-1}
$$

TWAP from $t_k$ to $t_n$

$$
\frac{\Delta t_k}{t_n - t_k}p_k + \frac{\Delta t_{k+1}}{t_n - t_k}p_{k+1} + ... + \frac{\Delta t_{n-1}}{t_n - t_k}p_{n-1}
= \frac{\sum_{i=k}^{n-1} \Delta t_i  p_i}{t_n - t_k}
$$

$c_j =$ cumulative price up to $t_j = \sum_{i=0}^{j-1} \Delta t_i p_i$
