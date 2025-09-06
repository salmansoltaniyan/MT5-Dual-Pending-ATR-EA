//+------------------------------------------------------------------+
//|                                      Open Two Pending Orders.mq5 |
//|                                                Salman Soltaniyan |
//|                                             https://www.mql5.com |
//+------------------------------------------------------------------+
#property copyright "Salman Soltaniyan"
#property link      "https://www.mql5.com"
#property version   "1.00"

#include <Trade\Trade.mqh>
#include "CustomOptimization.mqh"

//--- Trade object
CTrade trade;
CCustomOptimization optimizer;

//--- Input parameters
input bool   DynamicLotSize    = true;   //Use Money Management
input double EquityPercent     = 2;      //Risk Percent if DynamicLotSize is true
input double FixedLotSize      = 0.1;    //Fixed LotSize if DynamicLotSize is false
input int    ATRPeriod         = 14;     //ATR Period
input double StopLossATR        = 2.0;    //StopLoss (ATR Multiplier)
input double RiskToRewardRatio = 2.0;    //Risk to Reward Ratio (e.g., 2.0 = 1:2)
input double TrailingStopATR   = 1.0;    //TrailingStop (ATR Multiplier)
input double PipsAwayATR       = 1.5;    //Distance from current price (ATR Multiplier)
input ulong Slippage          = 30;     //Slippage
input ulong  Magic             = 1111;   //Magic Number
input int    OptimizationMethod = 3;     //Optimization Method (1-4)

//--- Trend Direction Enum
enum ENUM_TRADE_DIRECTION
{
   TRADE_TREND_DIRECTION = 1,    //Trade with trend
   TRADE_COUNTER_TREND = 2,      //Trade counter trend
   TRADE_BOTH_DIRECTIONS = 3     //Trade both directions
};

//--- Trend Direction Enum for Ichimoku
enum ENUM_TREND_DIRECTION
{
   TREND_DIRECTION_UP = 1,       //Uptrend
   TREND_DIRECTION_DOWN = 2,     //Downtrend
   TREND_DIRECTION_NEUTRAL = 3   //Neutral/No trend
};

input ENUM_TRADE_DIRECTION TradeDirection = TRADE_BOTH_DIRECTIONS; //Trade Direction
input bool   UseTrendFilter     = true;   //Use trend direction filter
input int    IchimokuTenkan     = 9;      //Tenkan-sen period
input int    IchimokuKijun      = 26;     //Kijun-sen period
input int    IchimokuSenkou     = 52;     //Senkou Span B period
input double OrderDistanceMultiplier = 2.0; //Multiplier for order removal distance

//--- Global variables
double LotSize;
ulong  ticket1 = 0;
ulong  ticket2 = 0;
int    t = 0;
int    atrHandle = INVALID_HANDLE;  //ATR indicator handle
int    ichimokuHandle = INVALID_HANDLE; //Ichimoku indicator handle

//+------------------------------------------------------------------+
//| Get ATR value                                                    |
//+------------------------------------------------------------------+
double GetATR()
{
   double atr[];
   ArraySetAsSeries(atr, true);
   
   if(CopyBuffer(atrHandle, 0, 0, 1, atr) <= 0)
   {
      Print("Error copying ATR data");
      return 0;
   }
   
   return atr[0];
}

//+------------------------------------------------------------------+
//| Get trend direction using Ichimoku                               |
//+------------------------------------------------------------------+
ENUM_TREND_DIRECTION GetTrendDirection()
{
   if(!UseTrendFilter) return TREND_DIRECTION_NEUTRAL;
   
   double tenkan[], kijun[], senkouA[], senkouB[];
   ArraySetAsSeries(tenkan, true);
   ArraySetAsSeries(kijun, true);
   ArraySetAsSeries(senkouA, true);
   ArraySetAsSeries(senkouB, true);
   
   if(CopyBuffer(ichimokuHandle, 0, 0, 1, tenkan) <= 0) return TREND_DIRECTION_NEUTRAL;
   if(CopyBuffer(ichimokuHandle, 1, 0, 1, kijun) <= 0) return TREND_DIRECTION_NEUTRAL;
   if(CopyBuffer(ichimokuHandle, 2, 0, 1, senkouA) <= 0) return TREND_DIRECTION_NEUTRAL;
   if(CopyBuffer(ichimokuHandle, 3, 0, 1, senkouB) <= 0) return TREND_DIRECTION_NEUTRAL;
   
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick)) return TREND_DIRECTION_NEUTRAL;
   
   double currentPrice = (tick.bid + tick.ask) / 2;
   
   // Price above cloud and tenkan > kijun = uptrend
   if(currentPrice > MathMax(senkouA[0], senkouB[0]) && tenkan[0] > kijun[0])
      return TREND_DIRECTION_UP;
   // Price below cloud and tenkan < kijun = downtrend
   else if(currentPrice < MathMin(senkouA[0], senkouB[0]) && tenkan[0] < kijun[0])
      return TREND_DIRECTION_DOWN;
   
   return TREND_DIRECTION_NEUTRAL;
}

//+------------------------------------------------------------------+
//| Check if we should place buy stop order                          |
//+------------------------------------------------------------------+
bool ShouldPlaceBuyStop()
{
   if(TradeDirection == TRADE_BOTH_DIRECTIONS) return true;
   
   ENUM_TREND_DIRECTION trend = GetTrendDirection();
   
   switch(TradeDirection)
   {
      case TRADE_TREND_DIRECTION:
         return (trend == TREND_DIRECTION_UP);
      case TRADE_COUNTER_TREND:
         return (trend == TREND_DIRECTION_DOWN);
      default:
         return true;
   }
}

//+------------------------------------------------------------------+
//| Check if we should place sell stop order                         |
//+------------------------------------------------------------------+
bool ShouldPlaceSellStop()
{
   if(TradeDirection == TRADE_BOTH_DIRECTIONS) return true;
   
   ENUM_TREND_DIRECTION trend = GetTrendDirection();
   
   switch(TradeDirection)
   {
      case TRADE_TREND_DIRECTION:
         return (trend == TREND_DIRECTION_DOWN);
      case TRADE_COUNTER_TREND:
         return (trend == TREND_DIRECTION_UP);
      default:
         return true;
   }
}

//+------------------------------------------------------------------+
//| Check and remove orders that are too far from current price      |
//+------------------------------------------------------------------+
void CheckAndRemoveDistantOrders()
{
   double currentATR = GetATR();
   if(currentATR == 0) return;
   
   double pipsAwayPoints = currentATR * PipsAwayATR;
   double removalDistance = pipsAwayPoints * OrderDistanceMultiplier;
   
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick)) return;
   
   // Check BuyStop order
   if(ticket1 > 0)
   {
      if(OrderSelect(ticket1))
      {
         double orderPrice = OrderGetDouble(ORDER_PRICE_OPEN);
         double distance = MathAbs(tick.bid - orderPrice);
         
         // If price went below BuyStop by more than removal distance, delete the order
         if(tick.bid < orderPrice && distance > removalDistance)
         {
            if(trade.OrderDelete(ticket1))
            {
               Print("BuyStop order removed - price too far below: ", ticket1, " Distance: ", distance);
               ticket1 = 0;
            }
         }
      }
      else
      {
         // Order doesn't exist anymore, reset ticket
         ticket1 = 0;
      }
   }
   
   // Check SellStop order
   if(ticket2 > 0)
   {
      if(OrderSelect(ticket2))
      {
         double orderPrice = OrderGetDouble(ORDER_PRICE_OPEN);
         double distance = MathAbs(tick.ask - orderPrice);
         
         // If price went above SellStop by more than removal distance, delete the order
         if(tick.ask > orderPrice && distance > removalDistance)
         {
            if(trade.OrderDelete(ticket2))
            {
               Print("SellStop order removed - price too far above: ", ticket2, " Distance: ", distance);
               ticket2 = 0;
            }
         }
      }
      else
      {
         // Order doesn't exist anymore, reset ticket
         ticket2 = 0;
      }
   }
}

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
int OnInit()
{
   //--- Set magic number for trade operations
   trade.SetExpertMagicNumber(Magic);
   trade.SetDeviationInPoints(Slippage);
   
   //--- Create ATR indicator handle
   atrHandle = iATR(_Symbol, PERIOD_CURRENT, ATRPeriod);
   if(atrHandle == INVALID_HANDLE)
   {
      Print("Error creating ATR indicator handle");
      return(INIT_FAILED);
   }
   
   //--- Create Ichimoku handle for trend detection
   if(UseTrendFilter)
   {
      ichimokuHandle = iIchimoku(_Symbol, PERIOD_CURRENT, IchimokuTenkan, IchimokuKijun, IchimokuSenkou);
      if(ichimokuHandle == INVALID_HANDLE)
      {
         Print("Error creating Ichimoku indicator handle");
         return(INIT_FAILED);
      }
   }
   
   //--- Initialize optimizer
   if(optimizer.On_Init() != INIT_SUCCEEDED)
   {
      Print("Error initializing optimizer");
      return(INIT_FAILED);
   }
   
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   //--- Release ATR indicator handle
   if(atrHandle != INVALID_HANDLE)
   {
      IndicatorRelease(atrHandle);
      atrHandle = INVALID_HANDLE;
   }
   
   //--- Release Ichimoku indicator handle
   if(ichimokuHandle != INVALID_HANDLE)
   {
      IndicatorRelease(ichimokuHandle);
      ichimokuHandle = INVALID_HANDLE;
   }
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
   //--- Update optimizer
   optimizer.On_Tick();
   
   //--- Get current ATR value
   double currentATR = GetATR();
   if(currentATR == 0)
      return;
   
   //--- Check and remove orders that are too far from current price
   CheckAndRemoveDistantOrders();
   
   //--- Detect Open or Pending Orders
   int total = PositionsTotal() + OrdersTotal();
   t = 0;
   
   //--- Check for pending orders
   if(t == 0)
   {
      for(int i = 0; i < OrdersTotal(); i++)
      {
         if(OrderGetTicket(i) > 0)
         {
            if(OrderGetString(ORDER_SYMBOL) == _Symbol && OrderGetInteger(ORDER_MAGIC) == Magic)
            {
               t = 1;
               break;
            }
         }
      }
   }
   
   //--- If no pending order exist, place new pending orders
   if(t < 1)
   {
      //--- Calculate ATR-based values
      double stopLossPoints = currentATR * StopLossATR;
      double trailingStopPoints = currentATR * TrailingStopATR;
      double pipsAwayPoints = currentATR * PipsAwayATR;
      
      //--- Lot Size Calculation
      if(DynamicLotSize == true)
      {
         double RiskAmount = AccountInfoDouble(ACCOUNT_EQUITY) * (EquityPercent / 100);
         double TickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
         double Point_adj = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
         
         //--- Adjust tick value for 5-digit brokers
         if(Point_adj == 0.001 || Point_adj == 0.00001) 
            TickValue *= 10;
            
         double CalcLots = (Point_adj* RiskAmount / stopLossPoints) / TickValue;
         LotSize = CalcLots;
      }
      else 
         LotSize = FixedLotSize;
         
      //--- Lot size verification
      double MinLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
      double MaxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
      double LotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
      
      if(LotSize < MinLot)
         LotSize = MinLot;
      else if(LotSize > MaxLot)
         LotSize = MaxLot;
         
      //--- Normalize lot size
      if(LotStep == 0.1)
         LotSize = NormalizeDouble(LotSize, 1);
      else 
         LotSize = NormalizeDouble(LotSize, 2);
         
      //--- Get current prices
      MqlTick tick;
      if(!SymbolInfoTick(_Symbol, tick))
         return;
         
      double Point_val = SymbolInfoDouble(_Symbol, SYMBOL_POINT);
      int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
      
      //--- Calculate order levels using ATR
      double t1 = tick.ask + pipsAwayPoints; //BuyStop Entry Point
      double t2 = tick.bid - pipsAwayPoints; //SellStop Entry Point
      double sl1 = t1 - stopLossPoints;      //BuyStop StopLoss
      double sl2 = t2 + stopLossPoints;      //SellStop StopLoss
      double tp1 = t1 + (stopLossPoints * RiskToRewardRatio);    //BuyStop TakeProfit
      double tp2 = t2 - (stopLossPoints * RiskToRewardRatio);    //SellStop TakeProfit
      
      //--- Normalize prices
      t1 = NormalizeDouble(t1, digits);
      t2 = NormalizeDouble(t2, digits);
      sl1 = NormalizeDouble(sl1, digits);
      sl2 = NormalizeDouble(sl2, digits);
      tp1 = NormalizeDouble(tp1, digits);
      tp2 = NormalizeDouble(tp2, digits);
      
      //--- Place pending orders with trend direction filter
      if(ShouldPlaceBuyStop())
      {
         if(trade.BuyStop(LotSize, t1, _Symbol, sl1, tp1, ORDER_TIME_GTC, 0, "ZAY"))
            ticket1 = trade.ResultOrder();
      }
         
      if(ShouldPlaceSellStop())
      {
         if(trade.SellStop(LotSize, t2, _Symbol, sl2, tp2, ORDER_TIME_GTC, 0, "ZAY"))
            ticket2 = trade.ResultOrder();
      }
   }
   
   //--- delete other pending order once one converted to position.
   HandleTriggeredOrders();
   
   //--- Apply trailing stop to all open positions
   ApplyTrailingStopToAllPositions();
}

//+------------------------------------------------------------------+
//| Handle triggered orders                                          |
//+------------------------------------------------------------------+
void HandleTriggeredOrders()
{
   //--- Check if BuyStop was triggered and delete the SellStop order
   if(ticket1 > 0 && PositionSelectByTicket(ticket1))
   {
      if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY)
      {
         //--- Delete the other pending order
         if(ticket2 > 0)
         {
            trade.OrderDelete(ticket2);
            Print("pending order deleted =",ticket2);
            ticket2 = 0;
         }
      }
   }
   
   //--- Check if SellStop was triggered and delete the BuyStop order
   if(ticket2 > 0 && PositionSelectByTicket(ticket2))
   {
      if(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_SELL)
      {
         //--- Delete the other pending order
         if(ticket1 > 0)
         {
            trade.OrderDelete(ticket1);
               Print("pending order deleted =",ticket1);
            ticket1 = 0;
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Apply trailing stop to all open positions                       |
//+------------------------------------------------------------------+
void ApplyTrailingStopToAllPositions()
{
   //--- Get current ATR value
   double currentATR = GetATR();
   if(currentATR == 0)
      return;
   
   //--- Get current tick data
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol, tick))
      return;
      
   double trailingStopPoints = currentATR * TrailingStopATR;
   int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   
   //--- Loop through all open positions
   for(int i = 0; i < PositionsTotal(); i++)
   {
      //--- Select position by index
      if(PositionGetSymbol(i) != _Symbol)
         continue;
         
      //--- Check if position belongs to this EA (same magic number)
      if(PositionGetInteger(POSITION_MAGIC) != Magic)
         continue;
         
      //--- Get position details
      ulong ticket = PositionGetInteger(POSITION_TICKET);
      ENUM_POSITION_TYPE posType = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
      double OpenPrice = PositionGetDouble(POSITION_PRICE_OPEN);
      double CurrentSL = PositionGetDouble(POSITION_SL);
      double CurrentTP = PositionGetDouble(POSITION_TP);
      
      //--- Apply trailing stop based on position type
      if(posType == POSITION_TYPE_BUY)
      {
         //--- Trailing stop for Buy position
         if(tick.bid - OpenPrice > trailingStopPoints)
         {
            double NewSL = NormalizeDouble(tick.bid - trailingStopPoints, digits);
            if(NewSL > CurrentSL)
            {
               trade.PositionModify(ticket, NewSL, CurrentTP);
            }
         }
      }
      else if(posType == POSITION_TYPE_SELL)
      {
         //--- Trailing stop for Sell position
         if((OpenPrice - tick.ask) > trailingStopPoints)
         {
            double NewSL = NormalizeDouble(tick.ask + trailingStopPoints, digits);
            if(NewSL < CurrentSL || CurrentSL == 0)
            {
               trade.PositionModify(ticket, NewSL, CurrentTP);
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Custom optimization function                                     |
//+------------------------------------------------------------------+
double OnTester()
{
   return optimizer.On_Tester(OptimizationMethod);
}

//+------------------------------------------------------------------+
