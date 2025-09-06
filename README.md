# MT5 Dual Pending ATR EA

A MetaTrader 5 Expert Advisor that places dual pending orders (buy stop/sell stop) using ATR-based positioning with Ichimoku trend filtering, dynamic lot sizing, and intelligent trailing stop management.

## 🚀 Features

- **Dual Pending Orders**: Automatically places both buy stop and sell stop orders
- **ATR-Based Positioning**: Uses Average True Range for dynamic price level calculations
- **Trend Filtering**: Optional Ichimoku cloud analysis for trend confirmation
- **Dynamic Risk Management**: Adjustable lot sizing based on equity percentage
- **Intelligent Order Management**: Removes orders that drift too far from current price
- **Trailing Stop System**: ATR-based trailing stops for profit protection
- **Custom Optimization**: Includes multiple optimization methods for backtesting

## 📊 How It Works

1. **Setup Phase**: Places buy stop order above current price and sell stop order below current price
2. **ATR Calculation**: Uses ATR multipliers to determine order placement distances and stop levels
3. **Trend Analysis**: Optional Ichimoku filter to trade with or against the trend
4. **Order Execution**: When one order triggers, the opposite order is automatically deleted
5. **Risk Management**: Applies trailing stops to protect profits on open positions

## ⚙️ Input Parameters

### Core Settings
- `DynamicLotSize`: Enable/disable money management (default: true)
- `EquityPercent`: Risk percentage when using dynamic lot sizing (default: 2%)
- `FixedLotSize`: Fixed lot size when dynamic sizing is disabled (default: 0.1)

### ATR Configuration
- `ATRPeriod`: Period for ATR calculation (default: 14)
- `StopLossATR`: Stop loss distance as ATR multiplier (default: 2.0)
- `RiskToRewardRatio`: Take profit ratio (default: 2.0 = 1:2 risk/reward)
- `TrailingStopATR`: Trailing stop distance as ATR multiplier (default: 1.0)
- `PipsAwayATR`: Order placement distance from current price (default: 1.5)

### Trend Filtering
- `TradeDirection`: Trade with trend, counter-trend, or both directions
- `UseTrendFilter`: Enable Ichimoku trend analysis (default: true)
- `IchimokuTenkan`: Tenkan-sen period (default: 9)
- `IchimokuKijun`: Kijun-sen period (default: 26)
- `IchimokuSenkou`: Senkou Span B period (default: 52)

### Order Management
- `OrderDistanceMultiplier`: Distance multiplier for order removal (default: 2.0)
- `Magic`: Magic number for trade identification (default: 1111)
- `Slippage`: Maximum slippage in points (default: 30)

## 📈 Trading Strategy

The EA implements a breakout strategy:

1. **Market Analysis**: Analyzes current market conditions using ATR and optionally Ichimoku
2. **Order Placement**: Places pending orders at calculated distances from current price
3. **Breakout Detection**: Waits for price to break above (buy stop) or below (sell stop) the pending levels
4. **Position Management**: Applies trailing stops and manages risk automatically
5. **Order Cleanup**: Removes stale orders that become too distant from current price

## 🛠️ Installation

1. Copy `Open_Two_Pending_Orders_v2_salman.mq5` to your MetaTrader 5 `Experts` folder
2. Copy `CustomOptimization.mqh` to your MetaTrader 5 `Include` folder
3. Compile the EA in MetaEditor
4. Attach to your desired chart and configure parameters

## ⚠️ Risk Disclaimer

**Trading involves substantial risk and may not be suitable for all investors. Past performance is not indicative of future results. This EA is provided for educational purposes only. Always test thoroughly on demo accounts before using real money.**

## 📝 Version History

- **v2.00**: Initial release with dual pending orders and ATR-based positioning

## 👨‍💻 Author

**Salman Soltaniyan**
- Website: [https://www.mql5.com/en/users/salmansoltaniyan/](https://www.mql5.com/en/users/salmansoltaniyan/)

## 📄 License

This project is open source. Feel free to modify and distribute according to your needs.

## 🤝 Contributing

Contributions, issues, and feature requests are welcome! Feel free to check the issues page.

## ⭐ Support

If you find this EA helpful, please consider giving it a star on GitHub!
