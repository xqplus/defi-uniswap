## Uniswap V2

Official repos: 

- [v2-core](https://github.com/Uniswap/v2-core)
- [v2-periphery](https://github.com/Uniswap/v2-periphery)

A simple implement to deep understand uniswap v2 protocol in [here](/src/v2/)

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
