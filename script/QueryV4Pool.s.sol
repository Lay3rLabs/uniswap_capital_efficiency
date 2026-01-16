// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "forge-std/console2.sol";

interface IStateView {
    function getSlot0(bytes32 poolId)
        external
        view
        returns (uint160 sqrtPriceX96, int24 tick, uint24 protocolFee, uint24 lpFee);

    function getLiquidity(bytes32 poolId) external view returns (uint128 liquidity);
}

interface IERC20 {
    function decimals() external view returns (uint8);
    function symbol() external view returns (string memory);
}

/// @notice 512-bit mulDiv (Uniswap-style)
library FullMath {
    function mulDiv(uint256 a, uint256 b, uint256 denominator) internal pure returns (uint256 result) {
        unchecked {
            uint256 prod0;
            uint256 prod1;
            assembly {
                let mm := mulmod(a, b, not(0))
                prod0 := mul(a, b)
                prod1 := sub(sub(mm, prod0), lt(mm, prod0))
            }
            if (prod1 == 0) {
                require(denominator > 0, "DIV0");
                return prod0 / denominator;
            }
            require(denominator > prod1, "OVERFLOW");

            uint256 remainder;
            assembly {
                remainder := mulmod(a, b, denominator)
                prod1 := sub(prod1, gt(remainder, prod0))
                prod0 := sub(prod0, remainder)
            }

            uint256 twos = denominator & (~denominator + 1);
            assembly {
                denominator := div(denominator, twos)
                prod0 := div(prod0, twos)
                twos := add(div(sub(0, twos), twos), 1)
            }
            prod0 |= prod1 * twos;

            uint256 inv = (3 * denominator) ^ 2;
            inv *= 2 - denominator * inv;
            inv *= 2 - denominator * inv;
            inv *= 2 - denominator * inv;
            inv *= 2 - denominator * inv;
            inv *= 2 - denominator * inv;
            inv *= 2 - denominator * inv;

            result = prod0 * inv;
        }
    }
}

/// @notice TickMath (same as Uni v3/v4)
library TickMath {
    int24 internal constant MIN_TICK = -887272;
    int24 internal constant MAX_TICK =  887272;

    function getSqrtRatioAtTick(int24 tick) internal pure returns (uint160 sqrtPriceX96) {
        unchecked {
            int24 absTick = tick < 0 ? int24(-tick) : tick;
            require(absTick <= MAX_TICK, "T");

            uint256 ratio = absTick & 0x1 != 0
                ? 0xfffcb933bd6fad37aa2d162d1a594001
                : 0x100000000000000000000000000000000;

            if (absTick & 0x2 != 0) ratio = (ratio * 0xfff97272373d413259a46990580e213a) >> 128;
            if (absTick & 0x4 != 0) ratio = (ratio * 0xfff2e50f5f656932ef12357cf3c7fdcc) >> 128;
            if (absTick & 0x8 != 0) ratio = (ratio * 0xffe5caca7e10e4e61c3624eaa0941cd0) >> 128;
            if (absTick & 0x10 != 0) ratio = (ratio * 0xffcb9843d60f6159c9db58835c926644) >> 128;
            if (absTick & 0x20 != 0) ratio = (ratio * 0xff973b41fa98c081472e6896dfb254c0) >> 128;
            if (absTick & 0x40 != 0) ratio = (ratio * 0xff2ea16466c96a3843ec78b326b52861) >> 128;
            if (absTick & 0x80 != 0) ratio = (ratio * 0xfe5dee046a99a2a811c461f1969c3053) >> 128;
            if (absTick & 0x100 != 0) ratio = (ratio * 0xfcbe86c7900a88aedcffc83b479aa3a4) >> 128;
            if (absTick & 0x200 != 0) ratio = (ratio * 0xf987a7253ac413176f2b074cf7815e54) >> 128;
            if (absTick & 0x400 != 0) ratio = (ratio * 0xf3392b0822b70005940c7a398e4b70f3) >> 128;
            if (absTick & 0x800 != 0) ratio = (ratio * 0xe7159475a2c29b7443b29c7fa6e889d9) >> 128;
            if (absTick & 0x1000 != 0) ratio = (ratio * 0xd097f3bdfd2022b8845ad8f792aa5825) >> 128;
            if (absTick & 0x2000 != 0) ratio = (ratio * 0xa9f746462d870fdf8a65dc1f90e061e5) >> 128;
            if (absTick & 0x4000 != 0) ratio = (ratio * 0x70d869a156d2a1b890bb3df62baf32f7) >> 128;
            if (absTick & 0x8000 != 0) ratio = (ratio * 0x31be135f97d08fd981231505542fcfa6) >> 128;
            if (absTick & 0x10000 != 0) ratio = (ratio * 0x9aa508b5b7a84e1c677de54f3e99bc9) >> 128;
            if (absTick & 0x20000 != 0) ratio = (ratio * 0x5d6af8dedb81196699c329225ee604) >> 128;
            if (absTick & 0x40000 != 0) ratio = (ratio * 0x2216e584f5fa1ea926041bedfe98) >> 128;
            if (absTick & 0x80000 != 0) ratio = (ratio * 0x48a170391f7dc42444e8fa2) >> 128;

            if (tick > 0) ratio = type(uint256).max / ratio;

            sqrtPriceX96 = uint160((ratio >> 32) + (ratio % (1 << 32) == 0 ? 0 : 1));
        }
    }
}

library LiquidityAmounts {
    using FullMath for uint256;

    function getAmount0ForLiquidity(
        uint160 sqrtRatioAX96,
        uint160 sqrtRatioBX96,
        uint128 liquidity
    ) internal pure returns (uint256 amount0) {
        if (sqrtRatioAX96 > sqrtRatioBX96) (sqrtRatioAX96, sqrtRatioBX96) = (sqrtRatioBX96, sqrtRatioAX96);

        uint256 numerator1 = uint256(liquidity) << 96;
        uint256 numerator2 = uint256(sqrtRatioBX96) - uint256(sqrtRatioAX96);

        amount0 = FullMath.mulDiv(
            FullMath.mulDiv(numerator1, numerator2, uint256(sqrtRatioBX96)),
            1,
            uint256(sqrtRatioAX96)
        );
    }

    function getAmount1ForLiquidity(
        uint160 sqrtRatioAX96,
        uint160 sqrtRatioBX96,
        uint128 liquidity
    ) internal pure returns (uint256 amount1) {
        if (sqrtRatioAX96 > sqrtRatioBX96) (sqrtRatioAX96, sqrtRatioBX96) = (sqrtRatioBX96, sqrtRatioAX96);

        amount1 = FullMath.mulDiv(
            uint256(liquidity),
            uint256(sqrtRatioBX96) - uint256(sqrtRatioAX96),
            1 << 96
        );
    }

    function getAmountsForLiquidity(
        uint160 sqrtRatioX96,
        uint160 sqrtRatioAX96,
        uint160 sqrtRatioBX96,
        uint128 liquidity
    ) internal pure returns (uint256 amount0, uint256 amount1) {
        if (sqrtRatioAX96 > sqrtRatioBX96) (sqrtRatioAX96, sqrtRatioBX96) = (sqrtRatioBX96, sqrtRatioAX96);

        if (sqrtRatioX96 <= sqrtRatioAX96) {
            amount0 = getAmount0ForLiquidity(sqrtRatioAX96, sqrtRatioBX96, liquidity);
            amount1 = 0;
        } else if (sqrtRatioX96 < sqrtRatioBX96) {
            amount0 = getAmount0ForLiquidity(sqrtRatioX96, sqrtRatioBX96, liquidity);
            amount1 = getAmount1ForLiquidity(sqrtRatioAX96, sqrtRatioX96, liquidity);
        } else {
            amount0 = 0;
            amount1 = getAmount1ForLiquidity(sqrtRatioAX96, sqrtRatioBX96, liquidity);
        }
    }
}

contract QueryV4EfficiencyMulti is Script {
    uint256 internal constant Q192 = 2 ** 192;
    uint256 internal constant NOTIONAL0 = 10_000;
    address internal constant STATE_VIEW = 0x7fFE42C4a5DEeA5b0feC41C94C136Cf115597227;

    struct PoolState {
        uint160 sqrtPriceX96;
        int24 tick;
        uint256 price1Per0X192;
        uint256 notional0;
        int24 tickSpacing;
        uint256 currentPrice_1e18;
        uint8 token0Decimals;
        uint8 token1Decimals;
        string symbol0;
        string symbol1;
    }

    function run(bytes32 poolId, address tokenA, address tokenB) external {
        // Sort tokens by address (Uniswap convention)
        (address token0, address token1) = tokenA < tokenB ? (tokenA, tokenB) : (tokenB, tokenA);

        PoolState memory ps;
        ps.token0Decimals = IERC20(token0).decimals();
        ps.token1Decimals = IERC20(token1).decimals();
        ps.symbol0 = IERC20(token0).symbol();
        ps.symbol1 = IERC20(token1).symbol();

        console2.log("Token0:", ps.symbol0, ps.token0Decimals);
        console2.log("Token1:", ps.symbol1, ps.token1Decimals);

        {
            IStateView sv = IStateView(STATE_VIEW);
            uint24 protocolFee;
            uint24 lpFee;
            uint128 activeL;
            (ps.sqrtPriceX96, ps.tick, protocolFee, lpFee) = sv.getSlot0(poolId);
            activeL = sv.getLiquidity(poolId);

            console2.log("=== Uniswap v4 Pool ===");
            console2.log("tick:", int256(ps.tick));
            console2.log("lpFee %:", uint256(lpFee) / 10000);
            console2.log("");
        }

        ps.price1Per0X192 = uint256(ps.sqrtPriceX96) * uint256(ps.sqrtPriceX96);
        ps.currentPrice_1e18 = _token0PerToken1(ps.sqrtPriceX96, ps.token0Decimals, ps.token1Decimals);

        console2.log("Current price:", ps.currentPrice_1e18 / 1e18);
        console2.log("");

        ps.notional0 = NOTIONAL0 * (10 ** ps.token0Decimals);
        ps.tickSpacing = _envOrDefaultInt24("TICK_SPACING", 60);

        console2.log("Position size (token0):", NOTIONAL0);
        console2.log("");

        console2.log("=== Range simulations (around current tick) ===");

        _runSimulations(ps);
    }

    function _runSimulations(PoolState memory ps) internal pure {
        uint16[5] memory deltas = [uint16(50), uint16(100), uint16(198), uint16(488), uint16(953)];
        string[5] memory labels = ["+-0.5%", "+-1%", "+-2%", "+-5%", "+-10%"];

        for (uint256 i = 0; i < deltas.length; i++) {
            int24 dt = int24(int256(uint256(deltas[i])));
            int24 tickLower = _snapDown(ps.tick - dt, ps.tickSpacing);
            int24 tickUpper = _snapUp(ps.tick + dt, ps.tickSpacing);

            if (tickLower >= tickUpper) {
                console2.log("bad snapped range, skipping:", labels[i]);
                continue;
            }

            _simulateOne(labels[i], ps, tickLower, tickUpper);
        }
    }

    function _simulateOne(
        string memory label,
        PoolState memory ps,
        int24 tickLower,
        int24 tickUpper
    ) internal pure {
        uint160 sqrtLower = TickMath.getSqrtRatioAtTick(tickLower);
        uint160 sqrtUpper = TickMath.getSqrtRatioAtTick(tickUpper);

        // Price at boundaries
        uint256 priceLower_1e18 = _token0PerToken1(sqrtLower, ps.token0Decimals, ps.token1Decimals);
        uint256 priceUpper_1e18 = _token0PerToken1(sqrtUpper, ps.token0Decimals, ps.token1Decimals);

        bool inRangeNow = (tickLower <= ps.tick) && (ps.tick < tickUpper);

        // Scale approach: compute value-per-unit-liquidity then scale L to match notional.
        uint128 L_UNIT = 1e12;

        (uint256 a0_unit, uint256 a1_unit) =
            LiquidityAmounts.getAmountsForLiquidity(ps.sqrtPriceX96, sqrtLower, sqrtUpper, L_UNIT);

        // value in token0 raw:
        // token0 value = amount0 + amount1 / (token1/token0)
        uint256 a1_as0_unit = _token1ToToken0(a1_unit, ps.price1Per0X192, ps.token0Decimals, ps.token1Decimals);
        uint256 value0_per_unit = a0_unit + a1_as0_unit;

        if (value0_per_unit == 0) {
            console2.log(label, "value/unit=0, skipping");
            return;
        }

        uint256 L_target_256 = FullMath.mulDiv(ps.notional0, L_UNIT, value0_per_unit);
        if (L_target_256 > type(uint128).max) {
            console2.log(label, "L too big, skipping");
            return;
        }

        uint128 L_target = uint128(L_target_256);

        (uint256 amt0, uint256 amt1) =
            LiquidityAmounts.getAmountsForLiquidity(ps.sqrtPriceX96, sqrtLower, sqrtUpper, L_target);

        uint256 amt1_as0 = _token1ToToken0(amt1, ps.price1Per0X192, ps.token0Decimals, ps.token1Decimals);
        uint256 rangeValue0 = amt0 + amt1_as0;

        // Full range for same L
        uint160 sqrtMin = TickMath.getSqrtRatioAtTick(TickMath.MIN_TICK);
        uint160 sqrtMax = TickMath.getSqrtRatioAtTick(TickMath.MAX_TICK);

        (uint256 fr0, uint256 fr1) =
            LiquidityAmounts.getAmountsForLiquidity(ps.sqrtPriceX96, sqrtMin, sqrtMax, L_target);

        uint256 fr1_as0 = _token1ToToken0(fr1, ps.price1Per0X192, ps.token0Decimals, ps.token1Decimals);
        uint256 fullRangeValue0 = fr0 + fr1_as0;

        uint256 eff_1e18 = FullMath.mulDiv(fullRangeValue0, 1e18, rangeValue0);

        // Output
        uint256 dec0Scale = 10 ** ps.token0Decimals;
        uint256 dec1Scale = 10 ** ps.token1Decimals;

        uint256 pLow = priceLower_1e18 / 1e18;
        uint256 pHigh = priceUpper_1e18 / 1e18;
        uint256 a0 = amt0 / dec0Scale;
        uint256 a1 = amt1 / dec1Scale;
        uint256 eff = eff_1e18 / 1e18;

        console2.log("----------------------------------------");
        console2.log("Range:", label);
        console2.log("price range:", pLow, pHigh);
        console2.log("in range:", inRangeNow);
        console2.log(ps.symbol0, a0);
        console2.log(ps.symbol1, a1);
        console2.log("capital efficiency:", eff);
    }

    // ---------------- price helpers ----------------
    function _token0PerToken1(uint160 sqrtPriceX96, uint8, uint8) internal pure returns (uint256 price_1e18) {
        // Returns token0 per token1 (e.g., USDC per ETH = ~3000) scaled by 1e18
        uint256 price1Per0X192 = uint256(sqrtPriceX96) * uint256(sqrtPriceX96);
        price_1e18 = FullMath.mulDiv(price1Per0X192, 1e30, Q192);
    }

    function _pctDiff_1e4(uint256 x_1e18, uint256 base_1e18) internal pure returns (int256) {
        // returns percent difference scaled by 1e4 (i.e. 10000 = 1.0000%)
        if (x_1e18 >= base_1e18) {
            uint256 ratio_1e18 = FullMath.mulDiv(x_1e18, 1e18, base_1e18);
            uint256 pct_1e4_u = (ratio_1e18 - 1e18) * 10000 / 1e18;
            return int256(pct_1e4_u);
        } else {
            uint256 ratio_1e18 = FullMath.mulDiv(x_1e18, 1e18, base_1e18);
            uint256 pct_1e4_u = (1e18 - ratio_1e18) * 10000 / 1e18;
            return -int256(pct_1e4_u);
        }
    }

    // ---------------- decimal conversion helper ----------------
    function _token1ToToken0(uint256 amount1Raw, uint256 price1Per0X192, uint8 dec0, uint8 dec1) internal pure returns (uint256) {
        // price1Per0X192 = (token1_raw / token0_raw) in Q192
        // token0_raw per token1_raw = Q192 / price1Per0X192
        // Then adjust for decimal difference:
        // amount0_raw = amount1_raw * (token0_raw/token1_raw) / 10^(dec1-dec0)
        uint256 token0PerToken1RawX192 = FullMath.mulDiv(Q192, Q192, price1Per0X192);
        uint256 decimalsFactor = 10 ** (dec1 > dec0 ? dec1 - dec0 : 0);
        if (dec1 > dec0) {
            return FullMath.mulDiv(amount1Raw, token0PerToken1RawX192, Q192) / decimalsFactor;
        } else {
            uint256 invFactor = 10 ** (dec0 - dec1);
            return FullMath.mulDiv(amount1Raw, token0PerToken1RawX192, Q192) * invFactor;
        }
    }

    // ---------------- snapping helpers ----------------
    // We floor/ceil ticks to multiples of spacing.
    // Handles negative ticks correctly.
    function _snapDown(int24 t, int24 spacing) internal pure returns (int24) {
        if (spacing <= 0) return t;
        int256 s = int256(spacing);
        int256 x = int256(t);

        int256 r = x % s;
        if (r < 0) r += s;
        return int24(x - r);
    }

    function _snapUp(int24 t, int24 spacing) internal pure returns (int24) {
        if (spacing <= 0) return t;
        int256 s = int256(spacing);
        int256 x = int256(t);

        int256 r = x % s;
        if (r < 0) r += s;
        if (r == 0) return int24(x);
        return int24(x + (s - r));
    }

    // ---------------- env helpers ----------------
    function _envOrDefaultInt24(string memory key, int24 defaultValue) internal returns (int24) {
        try this._readEnvInt(key) returns (int256 v) {
            require(v >= type(int24).min && v <= type(int24).max, "env int24 overflow");
            return int24(v);
        } catch {
            return defaultValue;
        }
    }

    function _readEnvInt(string memory key) external view returns (int256) {
        return vm.envInt(key);
    }
}
