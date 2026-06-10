//+------------------------------------------------------------------+
//|                                                   MonteCarlo.mqh |
//|   XAUUSD Hybrid EA - Phase 1.5 Monte Carlo stability analysis    |
//|                                                                  |
//| Runs automatically at the end of a SINGLE Strategy Tester run    |
//| (never during optimization - that would slow the agents down).   |
//| It resamples the backtest's closed trades with four kinds of     |
//| disturbance:                                                     |
//|   1. trade sequence shuffle (Fisher-Yates)                       |
//|   2. execution noise (random extra cost per trade)               |
//|   3. outcome disturbance (randomly drop % of winning trades)     |
//|   4. position sizing disturbance (+/- % on each trade result)    |
//| and writes montecarlo_report.csv plus a one-line verdict in      |
//| mc_status.txt that the dashboard shows on live charts.           |
//+------------------------------------------------------------------+
#ifndef XHE_MONTECARLO_MQH
#define XHE_MONTECARLO_MQH

#define XHE_MC_REPORT "XAUUSD_Hybrid_EA\\montecarlo_report.csv"
#define XHE_MC_STATUS "XAUUSD_Hybrid_EA\\mc_status.txt"

//+------------------------------------------------------------------+
//| Uniform random helpers                                           |
//+------------------------------------------------------------------+
double MCRand01()
  {
   return MathRand() / 32767.0;
  }

double MCRandRange(const double a, const double b)
  {
   return a + (b - a) * MCRand01();
  }

//+------------------------------------------------------------------+
//| Percentile from an ASCENDING-sorted array (p in 0..1)            |
//+------------------------------------------------------------------+
double MCPercentile(const double &sorted[], const double p)
  {
   int n = ArraySize(sorted);
   if(n == 0)
      return 0.0;
   int i = (int)MathFloor(p * (n - 1));
   if(i < 0) i = 0;
   if(i > n - 1) i = n - 1;
   return sorted[i];
  }

//+------------------------------------------------------------------+
//| Load the last verdict for the live dashboard                     |
//+------------------------------------------------------------------+
void MCStatusLoad()
  {
   if(!FileIsExist(XHE_MC_STATUS))
      return;
   int fh = FileOpen(XHE_MC_STATUS, FILE_READ | FILE_TXT | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE);
   if(fh == INVALID_HANDLE)
      return;
   string s = FileReadString(fh);
   FileClose(fh);
   if(s != "")
      g_mcStatus = s;
  }

//+------------------------------------------------------------------+
//| Persist the verdict                                              |
//+------------------------------------------------------------------+
void MCStatusSave(const string status)
  {
   int fh = FileOpen(XHE_MC_STATUS, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh == INVALID_HANDLE)
      return;
   FileWriteString(fh, status);
   FileClose(fh);
  }

//+------------------------------------------------------------------+
//| The simulation itself. Called from OnTester (single run only).   |
//+------------------------------------------------------------------+
void RunMonteCarlo()
  {
   if(!InpMCEnabled)
      return;

   //--- collect the backtest's closed trades (profit incl. costs, lot)
   double profits[], lots[];
   int n = 0;
   if(!HistorySelect(0, TimeCurrent() + 60))
      return;
   int total = HistoryDealsTotal();
   for(int i = 0; i < total; i++)
     {
      ulong tk = HistoryDealGetTicket(i);
      if(tk == 0)
         continue;
      if(HistoryDealGetString(tk, DEAL_SYMBOL) != _Symbol)
         continue;
      long entry = HistoryDealGetInteger(tk, DEAL_ENTRY);
      if(entry != DEAL_ENTRY_OUT && entry != DEAL_ENTRY_INOUT && entry != DEAL_ENTRY_OUT_BY)
         continue;
      double p = HistoryDealGetDouble(tk, DEAL_PROFIT)
               + HistoryDealGetDouble(tk, DEAL_SWAP)
               + HistoryDealGetDouble(tk, DEAL_COMMISSION);
      n++;
      ArrayResize(profits, n);
      ArrayResize(lots, n);
      profits[n - 1] = p;
      lots[n - 1]    = HistoryDealGetDouble(tk, DEAL_VOLUME);
     }
   if(n < 10)
     {
      Print("Monte Carlo skipped: only ", n, " closed trades (need >= 10)");
      return;
     }

   int iters = (int)MathMax(100.0, MathMin((double)InpMCIterations, 10000.0));
   double deposit = TesterStatistics(STAT_INITIAL_DEPOSIT);
   if(deposit <= 0.0)
      deposit = AccountInfoDouble(ACCOUNT_BALANCE);
   double pv = PointValueUSD();
   MathSrand((int)TimeLocal());

   double rets[], dds[], pfs[], sharpes[];
   ArrayResize(rets, iters);
   ArrayResize(dds, iters);
   ArrayResize(pfs, iters);
   ArrayResize(sharpes, iters);
   int ruined = 0, positive = 0, passIters = 0;

   int fh = FileOpen(XHE_MC_REPORT, FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(fh != INVALID_HANDLE)
     {
      FileWriteString(fh, "MONTE CARLO SIMULATION RESULTS\r\n");
      FileWriteString(fh, StringFormat("Generated,%s,Iterations,%d,Trades,%d,Deposit,%.2f\r\n",
                       TimeToString(TimeCurrent(), TIME_DATE | TIME_MINUTES), iters, n, deposit));
      FileWriteString(fh, StringFormat("Disturbances,RemoveWinners %.1f%%,Noise %.0f pts,Sizing +/-%.1f%%,Ruin at -%.0f%%\r\n",
                       InpMCRemoveWinnersPct, InpMCNoisePoints, InpMCSizingVarPct, InpMCRuinLossPct));
      FileWriteString(fh, "\r\nIteration,Return %,Max DD %,Profit Factor,Sharpe,Status\r\n");
     }

   //--- simulation loop -------------------------------------------
   for(int it = 0; it < iters; it++)
     {
      // 1) outcome disturbance + execution noise + sizing disturbance
      double sim[];
      ArrayResize(sim, n);
      int m = 0;
      for(int i = 0; i < n; i++)
        {
         if(profits[i] > 0.0 && MCRand01() < InpMCRemoveWinnersPct / 100.0)
            continue;                                   // winner removed
         double p = profits[i] * (1.0 + MCRandRange(-InpMCSizingVarPct, InpMCSizingVarPct) / 100.0);
         p -= MCRand01() * InpMCNoisePoints * pv * lots[i];  // extra cost
         sim[m] = p;
         m++;
        }
      if(m < 5)
        {
         rets[it] = -100.0; dds[it] = 100.0; pfs[it] = 0.0; sharpes[it] = 0.0;
         ruined++;
         if(fh != INVALID_HANDLE)
            FileWriteString(fh, StringFormat("%d,-100.00,100.00,0.00,0.000,RUIN\r\n", it + 1));
         continue;
        }
      ArrayResize(sim, m);

      // 2) trade sequence shuffle (Fisher-Yates)
      for(int i = m - 1; i > 0; i--)
        {
         int j = (int)(MCRand01() * (i + 1));
         if(j > i) j = i;
         double t = sim[i]; sim[i] = sim[j]; sim[j] = t;
        }

      // 3) equity walk
      double eq = deposit, peak = deposit, maxDD = 0.0;
      double grossWin = 0.0, grossLoss = 0.0, sum = 0.0, sum2 = 0.0;
      bool isRuined = false;
      for(int i = 0; i < m; i++)
        {
         eq += sim[i];
         if(eq > peak)
            peak = eq;
         double dd = (peak > 0.0) ? (peak - eq) / peak * 100.0 : 100.0;
         if(dd > maxDD)
            maxDD = dd;
         if(sim[i] > 0.0) grossWin  += sim[i];
         else             grossLoss -= sim[i];
         sum  += sim[i];
         sum2 += sim[i] * sim[i];
         if(eq <= deposit * (1.0 - InpMCRuinLossPct / 100.0))
            isRuined = true;
        }

      rets[it] = (eq - deposit) / deposit * 100.0;
      dds[it]  = maxDD;
      pfs[it]  = (grossLoss > 0.0) ? grossWin / grossLoss : ((grossWin > 0.0) ? 99.0 : 0.0);
      double mean = sum / m;
      double var  = sum2 / m - mean * mean;
      sharpes[it] = (var > 0.0) ? mean / MathSqrt(var) : 0.0;

      if(isRuined)      ruined++;
      if(eq > deposit)  positive++;
      if(!isRuined && eq > deposit && maxDD <= 15.0)
         passIters++;

      if(fh != INVALID_HANDLE)
         FileWriteString(fh, StringFormat("%d,%.2f,%.2f,%.2f,%.3f,%s\r\n",
                          it + 1, rets[it], dds[it], pfs[it], sharpes[it],
                          isRuined ? "RUIN" : "OK"));
     }

   //--- aggregate statistics --------------------------------------
   double sRets[], sDds[], sPfs[], sSharpes[];
   ArrayCopy(sRets, rets);       ArraySort(sRets);
   ArrayCopy(sDds, dds);         ArraySort(sDds);
   ArrayCopy(sPfs, pfs);         ArraySort(sPfs);
   ArrayCopy(sSharpes, sharpes); ArraySort(sSharpes);

   double medRet   = MCPercentile(sRets, 0.50);
   double medDD    = MCPercentile(sDds, 0.50);
   double worstDD  = sDds[ArraySize(sDds) - 1];
   double dd95     = MCPercentile(sDds, 0.95);
   double mcPF     = MCPercentile(sPfs, 0.50);
   double mcSharpe = MCPercentile(sSharpes, 0.50);
   double pRuin    = (double)ruined   / iters * 100.0;
   double pPos     = (double)positive / iters * 100.0;
   double passRate = (double)passIters / iters * 100.0;

   bool pass = (pRuin < 5.0 && pPos > 70.0 && dd95 <= 15.0 && mcPF >= 1.30);

   if(fh != INVALID_HANDLE)
     {
      FileWriteString(fh, "\r\nSUMMARY STATISTICS\r\n");
      FileWriteString(fh, StringFormat("Median Return %%,%.2f\r\n", medRet));
      FileWriteString(fh, StringFormat("Median Drawdown %%,%.2f\r\n", medDD));
      FileWriteString(fh, StringFormat("Worst Drawdown %%,%.2f\r\n", worstDD));
      FileWriteString(fh, StringFormat("95%% Drawdown Percentile,%.2f\r\n", dd95));
      FileWriteString(fh, StringFormat("Monte Carlo Profit Factor,%.2f\r\n", mcPF));
      FileWriteString(fh, StringFormat("Monte Carlo Sharpe Ratio,%.3f\r\n", mcSharpe));
      FileWriteString(fh, StringFormat("Probability of Ruin %%,%.2f\r\n", pRuin));
      FileWriteString(fh, StringFormat("Probability of Positive Return %%,%.2f\r\n", pPos));
      FileWriteString(fh, StringFormat("Pass Rate %%,%.2f\r\n", passRate));
      FileWriteString(fh, "\r\nPASS CRITERIA,P(ruin)<5%,P(positive)>70%,DD95<=15%,PF>=1.30\r\n");
      FileWriteString(fh, StringFormat("STATUS,%s\r\n", pass ? "PASS" : "FAIL"));
      FileClose(fh);
     }

   string status = StringFormat("%s %s", pass ? "PASS" : "FAIL",
                                TimeToString(TimeCurrent(), TIME_DATE));
   g_mcStatus = status;
   MCStatusSave(status);

   PrintFormat("Monte Carlo %s: medRet %.1f%%, medDD %.1f%%, DD95 %.1f%%, worstDD %.1f%%, "
               "PF %.2f, Sharpe %.2f, P(ruin) %.1f%%, P(pos) %.1f%%, passRate %.1f%%",
               pass ? "PASS" : "FAIL", medRet, medDD, dd95, worstDD,
               mcPF, mcSharpe, pRuin, pPos, passRate);
  }

#endif // XHE_MONTECARLO_MQH
