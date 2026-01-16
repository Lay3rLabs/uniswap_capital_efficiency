# Uniswap pool capital efficiency

Script that queries a Uniswap v4 pool, grabs the live tick/price + active liquidity, then simulates LP ranges around the current price (0.5%, 1%, 2%, 5%, 10%). The efficiency shows how much depth you get for the capital compared to full range.

## Usage

```bash
make query \
  RPC_URL=https://eth-mainnet.g.alchemy.com/v2/<YOUR_API_KEY> \
  POOL_ID=0xdce6394339af00981949f5f3baf27e3610c76326a700af57e4b3e3ae4977f78d \
  TOKEN0=0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48 \
  TOKEN1=0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2
```

Example uses [ETH/USDC pool](https://app.uniswap.org/explore/pools/ethereum/0xdce6394339af00981949f5f3baf27e3610c76326a700af57e4b3e3ae4977f78d). Tokens are auto-sorted.

```
== Logs ==
  Token0: USDC 6
  Token1: WETH 18
  === Uniswap v4 Pool ===
  tick: -195378
  lpFee %: 0

  Current price: 3275

  Position size (token0): 10000

  === Range simulations (around current tick) ===
  ----------------------------------------
  Range: +-0.5%
  price range: 3242 3301
  in range: true
  USDC 9999
  WETH 0
  capital efficiency: 258
  ----------------------------------------
  Range: +-1%
  price range: 3242 3320
  in range: true
  USDC 9999
  WETH 0
  capital efficiency: 146
  ----------------------------------------
  Range: +-2%
  price range: 3203 3340
  in range: true
  USDC 9999
  WETH 0
  capital efficiency: 101
  ----------------------------------------
  Range: +-5%
  price range: 3108 3442
  in range: true
  USDC 9999
  WETH 0
  capital efficiency: 40
  ----------------------------------------
  Range: +-10%
  price range: 2963 3611
  in range: true
  USDC 9999
  WETH 0
  capital efficiency: 20
```
