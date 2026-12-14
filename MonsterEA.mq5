 //+------------------------------------------------------------------+
 //| MONSTER EA - Sniper SMC Hunter                                   |
 //| Created & Systemised by Cwenga Njenje                            |
 //+------------------------------------------------------------------+
 #property copyright "Cwenga Njenje"
 #property version   "1.00"
 input double RiskPercent = 1.0;
 input double RiskReward = 2.0;
 input int MaxTradesPerDay = 1;
 input int FVG_MinSize_Points = 50;
 input int MagicNumber = 20261214;
 input string TradeComment = "MONSTER EA";
 //--- Zone Types
 enum ZONE_TYPE
 {
 ZONE_FVG = 0,
 ZONE_ORDER_BLOCK,
 ZONE_SUPPLY,
 ZONE_DEMAND,
 ZONE_BREAKER,
 ZONE_MITIGATION
 };
 struct SniperZone
 {
 ZONE_TYPE type;
 double top;
 double bottom;
 datetime time;
 bool isFresh;
 bool isMitigated;
 };
 input bool UseFVG = true;
 input bool UseOrderBlock = true;
 input bool UseSupplyDemand = true;
 input bool UseBreaker = true;
 input bool UseMitigation = true;
 input bool OnlyFreshZones = true;
 // PART 3 - LIQUIDITY + CHoCH
 bool CheckLiquiditySweep(bool isBuySetup)
 {
 double high20 = iHigh(_Symbol, PERIOD_H1, iHighest(_Symbol, PERIOD_H1, MODE_HIGH, 20, 1));
 double low20 = iLow(_Symbol, PERIOD_H1, iLowest(_Symbol, PERIOD_H1, MODE_LOW, 20, 1));
 double close1 = iClose(_Symbol, PERIOD_H1, 1);
 double close2 = iClose(_Symbol, PERIOD_H1, 2);
 if(!isBuySetup)
 {
 if(close2 > high20 && close1 < high20) return true;
 }
 else
 {
 if(close2 < low20 && close1 > low20) return true;
 }
 return false;
 }
 bool CheckCHoCH(bool isBuySetup)
 {
 double c1 = iClose(_Symbol, PERIOD_H1, 1);
 double c2 = iClose(_Symbol, PERIOD_H1, 2);
 double c3 = iClose(_Symbol, PERIOD_H1, 3);
 if(isBuySetup && c3 > c2 && c1 > c2) return true;
 if(!isBuySetup && c3 < c2 && c1 < c2) return true;
 return false;
 }
 bool IsSniperSetup(bool isBuySetup)
 {
 bool sweep = CheckLiquiditySweep(isBuySetup);
 bool choch = CheckCHoCH(isBuySetup);
 if(sweep && choch) return true;
 return false;
 }
 // PART 4 - ENTRY
 #include <Trade\Trade.mqh>
 CTrade trade;
 bool FindFVG(bool isBuy, double &zoneTop, double &zoneBottom)
 {
 double high1 = iHigh(_Symbol, PERIOD_M15, 3);
 double low1 = iLow(_Symbol, PERIOD_M15, 3);
 double high3 = iHigh(_Symbol, PERIOD_M15, 1);
 double low3 = iLow(_Symbol, PERIOD_M15, 1);
 if(isBuy && low1 > high3)
 {
 zoneTop = low1;
 zoneBottom = high3;
 if((zoneTop - zoneBottom) >= FVG_MinSize_Points * _Point) return true;
 }
 if(!isBuy && high1 < low3)
 {
 zoneTop = low3;
 zoneBottom = high1;
 if((zoneTop - zoneBottom) >= FVG_MinSize_Points * _Point) return true;
 }
 return false;
 }
 int TradesToday()
 {
 int count = 0;
 MqlDateTime now; TimeToStruct(TimeCurrent(), now);
 for(int i = HistoryDealsTotal()-1; i >= 0; i--)
 {
 ulong ticket = HistoryDealGetTicket(i);
 if(ticket == 0) continue;
 MqlDateTime dt; TimeToStruct(HistoryDealGetInteger(ticket, DEAL_TIME), dt);
 if(dt.day == now.day && dt.mon == now.mon && dt.year == now.year) count++;
 }
 return count;
 }
 void CheckForEntry()
 {
 if(TradesToday() >= MaxTradesPerDay) return;
 if(IsSniperSetup(true))
 {
 double top, bottom;
 if(FindFVG(true, top, bottom) && OnlyFreshZones)
 {
 double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
 double sl = bottom;
 double tp = ask + (ask - sl) * RiskReward;
 double lot = CalculateLot(sl, true);
 trade.Buy(lot, _Symbol, ask, sl, tp, TradeComment);
 return;
 }
 }
 if(IsSniperSetup(false))
 {
 double top, bottom;
 if(FindFVG(false, top, bottom) && OnlyFreshZones)
 {
 double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
 double sl = top;
 double tp = bid - (sl - bid) * RiskReward;
 double lot = CalculateLot(sl, false);
 trade.Sell(lot, _Symbol, bid, sl, tp, TradeComment);
 return;
 }
 }
 }
 void OnTick()
 {
 CheckForEntry();
 }
 // PART 5 - AUTO RISK + INIT
 double CalculateLot(double slPrice, bool isBuy)
 {
 double balance = AccountInfoDouble(ACCOUNT_BALANCE);
 double riskMoney = balance * RiskPercent / 100.0;
 double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
 double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
 double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
 double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
 double entry = isBuy ? ask : bid;
 double slDistance = MathAbs(entry - slPrice);
 if(slDistance == 0 || tickValue == 0) return 0.01;
 double lossPerLot = (slDistance / tickSize) * tickValue;
 double lot = riskMoney / lossPerLot;
 double minLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
 double maxLot = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
 lot = MathMax(minLot, MathMin(maxLot, lot));
 return NormalizeDouble(lot, 2);
 }
 bool IsInSupplyZone()
 {
 double c1 = iClose(_Symbol, PERIOD_M15, 1);
 double c2 = iClose(_Symbol, PERIOD_M15, 2);
 double c3 = iClose(_Symbol, PERIOD_M15, 3);
 if(c1 < c2 && c2 < c3 && (c3 - c1) > 100 * _Point) return true;
 return false;
 }
 bool IsInDemandZone()
 {
 double c1 = iClose(_Symbol, PERIOD_M15, 1);
 double c2 = iClose(_Symbol, PERIOD_M15, 2);
 double c3 = iClose(_Symbol, PERIOD_M15, 3);
 if(c1 > c2 && c2 > c3 && (c1 - c3) > 100 * _Point) return true;
 return false;
 }
 int OnInit()
 {
 Print("MONSTER EA - Sniper SMC Hunter Started");
 Print("Created & Systemised by Cwenga Njenje");
 Print("Risk: ", RiskPercent, "% | RR: 1:", RiskReward);
 return(INIT_SUCCEEDED);
 }
 void OnDeinit(const int reason)
 {
 Print("MONSTER EA Stopped");
 }