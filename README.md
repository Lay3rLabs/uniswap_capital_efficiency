# Uniswap pool capital efficiency

Script that queries a Uniswap v4 pool, grabs the live tick/price + active liquidity, then simulates LP ranges around the current price (±0.5%, ±1%, ±2%, ±5%, ±10%). The efficiency shows how much depth you get for the capital compared to full range.

## Usage

```bash
make query \
  RPC_URL=https://eth-mainnet.g.alchemy.com/v2/<YOUR_API_KEY> \
  POOL_ID=0xdce6394339af00981949f5f3baf27e3610c76326a700af57e4b3e3ae4977f78d \
  TOKEN0=0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48 \
  TOKEN1=0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2
```

Example uses [ETH/USDC pool](https://app.uniswap.org/explore/pools/ethereum/0xdce6394339af00981949f5f3baf27e3610c76326a700af57e4b3e3ae4977f78d). Tokens are auto-sorted.
