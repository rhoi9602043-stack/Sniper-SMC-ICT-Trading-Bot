#!/usr/bin/env python3
import os, sys, re, csv, json, time, html, urllib.request, urllib.error
from datetime import datetime, timedelta, timezone
import threading, queue
from pathlib import Path
from vpin_engine import VPINEngine
from hurst_engine import HurstEngine
OPENROUTER_API_KEY = ""
OPENROUTER_MODEL = "meta-llama/llama-3.1-70b-instruct"
GEMINI_API_KEY = ""
APPDATA = os.environ.get("APPDATA", "")
TERMINAL_HASH = "D0E8209F77C8CF37AD8BF550E51FF075"
TRADING_BOT = Path("C:/Trading_Bot")
NEWS_BIAS_FILE = TRADING_BOT / "g_news_bias.txt"
NEWS_SIGNAL_FILE = TRADING_BOT / "news_signal.txt"
TRADES_FILE = TRADING_BOT / "trade_history.csv"
WEEKLY_REPORT_FILE = TRADING_BOT / "weekly_ai_report.txt"
MQL5_FILES = Path(APPDATA) / "MetaQuotes" / "Terminal" / TERMINAL_HASH / "MQL5" / "Files"
POLL_INTERVAL = 60
FOREX_FACTORY_URL = "https://www.forexfactory.com/calendar"
HIGH_IMPACT_USD_KEYWORDS = ["non-farm employment", "nfp", "unemployment rate", "cpi", "consumer price index", "fed interest rate", "fomc", "gdp", "gross domestic product", "retail sales", "industrial production", "durable goods", "ism manufacturing", "ism services", "philadelphia fed", "empire state", "consumer confidence", "building permits", "housing starts", "existing home sales", "new home sales", "trade balance", "jolts", "adp employment", "core cpi", "ppc", "producer price index", "pce", "core pce", "personal spending", "personal income", "fed chair", "beige book", "treasury auction", "jobless claims", "current account", "wholesale inventories", "factory orders", "unemployment claims", "labor market", "inflation", "core inflation"]
def fetch_forexfactory_calendar():
    try:
        req = urllib.request.Request(FOREX_FACTORY_URL, headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"})
        with urllib.request.urlopen(req, timeout=15) as resp:
            raw = resp.read().decode("utf-8", errors="replace")
        events = []
        rows = re.findall(r'<tr[^>]*class="calendar__row[^"]*"[^>]*>(.*?)</tr>', raw, re.DOTALL)
        for row in rows:
            cur_match = re.search(r'<td[^>]*class="calendar__cell[^"]*currency"[^>]*>\s*<span[^>]*class="[^"]*cur-usd[^"]*"[^>]*>\s*USD\s*</span>', row, re.DOTALL | re.IGNORECASE)
            if not cur_match: continue
            impact_match = re.search(r'<span[^>]*class="[^"]*(?:impact-red|impact-orange)[^"]*"[^>]*>', row, re.DOTALL)
            if not impact_match: continue
            title_match = re.search(r'<span[^>]*class="calendar__event-title"[^>]*>(.*?)</span>', row, re.DOTALL)
            time_match = re.search(r'<td[^>]*class="calendar__cell[^"]*time"[^>]*>\s*(?:<span[^>]*>)?\s*([\d:]+(?:am|pm)?)', row, re.DOTALL | re.IGNORECASE)
            title = html.unescape(title_match.group(1).strip()) if title_match else ""
            event_time = html.unescape(time_match.group(1)) if time_match else ""
            events.append({"time": event_time, "currency": "USD", "impact": "high", "title": title})
        return events
    except Exception as e:
        print(f"[WARN] ForexFactory scrape failed: {e}")
    return []
def fetch_news_from_fallback():
    now = datetime.now(timezone.utc)
    weekday = now.weekday()
    events = []
    if weekday in (0, 1) and 14 <= now.hour <= 16:
        events.append({"time": "14:00", "currency": "USD", "impact": "high", "title": "CB Consumer Confidence / JOLTS Job Openings"})
    if weekday == 2:
        if 12 <= now.hour <= 14:
            events.append({"time": "12:30", "currency": "USD", "impact": "high", "title": "ADP Non-Farm Employment Change"})
        if 14 <= now.hour <= 16:
            events.append({"time": "14:30", "currency": "USD", "impact": "high", "title": "EIA Crude Oil Inventories"})
    if weekday == 3:
        if 12 <= now.hour <= 14:
            events.append({"time": "12:30", "currency": "USD", "impact": "high", "title": "Unemployment Claims / GDP"})
        if 14 <= now.hour <= 16:
            events.append({"time": "14:00", "currency": "USD", "impact": "high", "title": "Pending Home Sales / ISM (estimated)"})
    if weekday == 4:
        if 12 <= now.hour <= 14:
            events.append({"time": "12:30", "currency": "USD", "impact": "high", "title": "Non-Farm Employment Change / Unemployment Rate"})
        if 14 <= now.hour <= 16:
            events.append({"time": "14:00", "currency": "USD", "impact": "high", "title": "Michigan Consumer Sentiment (estimated)"})
    return events
def get_latest_usd_news():
    events = fetch_forexfactory_calendar()
    use_fallback = False
    if not events:
        events = fetch_news_from_fallback()
        use_fallback = True
    best_event = None
    for ev in events:
        if "title" in ev and ev["title"]:
            best_event = ev
            if use_fallback:
                break
    return best_event, use_fallback
def requests_post(url, headers=None, body=None, timeout=15):
    if body:
        data = json.dumps(body).encode("utf-8")
    else:
        data = None
    req = urllib.request.Request(url, data=data, headers=headers or {}, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except Exception:
        return None
def atomic_write(file_path: Path, content: str, encoding: str = "ascii"):
    file_path.parent.mkdir(parents=True, exist_ok=True)
    temp_file = file_path.with_name(f"{file_path.name}.tmp")
    try:
        temp_file.write_text(content, encoding=encoding)
        os.replace(temp_file, file_path)
    except Exception as e:
        if temp_file.exists():
            try:
                temp_file.unlink()
            except Exception:
                pass
        raise e

def openrouter_analyze_news(news_title):
    if not OPENROUTER_API_KEY or OPENROUTER_API_KEY == "INSERT_YOUR_OPENROUTER_KEY_HERE":
        print("[WARN] OPENROUTER_API_KEY not set.")
        return 0.0
    url = "https://openrouter.ai/api/v1/chat/completions"
    headers = {"Authorization": f"Bearer {OPENROUTER_API_KEY}", "Content-Type": "application/json"}
    payload = {"model": OPENROUTER_MODEL, "messages": [{"role": "system", "content": "You are a USD sentiment analyzer for XAUUSD. Output ONLY a single number between -1.0 and 1.0 after reasoning. 1.0=very bullish USD(bearish Gold), 0.0=neutral, -1.0=very bearish USD(bullish Gold)."}, {"role": "user", "content": f"News headline: {news_title}"}], "temperature": 0.1, "max_tokens": 300}
    try:
        resp = requests_post(url, headers=headers, body=payload, timeout=15)
        if resp is None: return 0.0
        content = resp["choices"][0]["message"]["content"].strip()
        match = re.search(r"(-?\d+\.?\d*)", content)
        if match:
            val = float(match.group(1))
            return max(-1.0, min(1.0, val))
    except Exception as e:
        print(f"[ERROR] OpenRouter API failed: {e}")
    return 0.0
def write_news_bias(value, vpin=None, hurst=None):
    payload = {"bias": round(value, 2)}
    if vpin is not None: payload["vpin"] = round(vpin, 4)
    if hurst is not None: payload["hurst"] = round(hurst, 4)
    content = json.dumps(payload)
    try:
        atomic_write(NEWS_BIAS_FILE, content, encoding="ascii")
        print(f"[BRIDGE] Wrote: {content}")
        atomic_write(MQL5_FILES / "g_news_bias.txt", content, encoding="ascii")
        atomic_write(NEWS_SIGNAL_FILE, "0", encoding="ascii")
        atomic_write(MQL5_FILES / "news_signal.txt", "0", encoding="ascii")
    except Exception as e:
        print(f"[ERROR] Failed to write bridge file: {e}")
def read_current_bridge_state():
    try:
        if NEWS_BIAS_FILE.exists():
            raw = NEWS_BIAS_FILE.read_text(encoding="ascii").strip()
            data = json.loads(raw)
            return {"bias": float(data.get("bias", 0.0)), "vpin": float(data.get("vpin", 0.5)), "hurst": float(data.get("hurst", 0.5))}
    except Exception:
        pass
    return {"bias": 0.0, "vpin": 0.5, "hurst": 0.5}
def gemini_weekly_analysis():
    if not GEMINI_API_KEY or GEMINI_API_KEY == "INSERT_YOUR_GEMINI_KEY_HERE":
        print("[WARN] GEMINI_API_KEY not set.")
        return
    if not TRADES_FILE.exists():
        print("[WEEKLY] No trade_history.csv found.")
        return
    trades = []
    try:
        with open(TRADES_FILE, "r", encoding="utf-8") as f:
            for row in csv.DictReader(f): trades.append(row)
    except Exception as e:
        print(f"[WEEKLY] Failed to read trades: {e}")
        return
    if not trades:
        print("[WEEKLY] No trades to analyze.")
        return
    total_trades = len(trades)
    winning = [t for t in trades if float(t.get("ProfitLoss", 0)) > 0]
    losing = [t for t in trades if float(t.get("ProfitLoss", 0)) <= 0]
    win_rate = (len(winning) / total_trades * 100) if total_trades > 0 else 0
    total_profit = sum(float(t.get("ProfitLoss", 0)) for t in trades)
    avg_win = sum(float(t.get("ProfitLoss", 0)) for t in winning) / len(winning) if winning else 0
    avg_loss = sum(float(t.get("ProfitLoss", 0)) for t in losing) / len(losing) if losing else 0
    summary = f"Weekly Trade Summary ({datetime.now().strftime('%Y-%m-%d')})\nTotal Trades: {total_trades}\nWins: {len(winning)} | Losses: {len(losing)}\nWin Rate: {win_rate:.1f}%\nTotal P&L: {total_profit:.2f}\nAvg Win: {avg_win:.2f} | Avg Loss: {avg_loss:.2f}\n"
    print(summary)
    url = f"https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-pro-exp-02-05:generateContent?key={GEMINI_API_KEY}"
    prompt = "You are a quantitative trading strategist specializing in SMC/ICT models on XAUUSD. Analyze the weekly trade data and produce numerical optimization recommendations for InpRiskPercent, InpPartialTPClosePct, InpTrailATRMultiplier, InpSnowballGrowthRate with 1-sentence reasoning each.\n\n" + summary
    payload = {"contents": [{"parts": [{"text": prompt}]}], "generationConfig": {"temperature": 0.4, "maxOutputTokens": 1024}}
    try:
        req = urllib.request.Request(url, data=json.dumps(payload).encode("utf-8"), headers={"Content-Type": "application/json"}, method="POST")
        with urllib.request.urlopen(req, timeout=30) as resp:
            result = json.loads(resp.read().decode("utf-8"))
        text = result["candidates"][0]["content"]["parts"][0]["text"] if "results" in result and result.get("results") else (result["candidates"][0]["content"]["parts"][0]["text"] if "candidates" in result and result["candidates"] else "No analysis.")
        report = "="*60 + f"\nWEEKLY AI REPORT\nGenerated: {datetime.now().strftime('%Y-%m-%d %H:%M')}\n" + "="*60 + "\n\n" + summary + "\n" + "-"*40 + "\nOPTIMIZATION SUGGESTIONS:\n" + text + "\n" + "="*60 + "\n"
        atomic_write(WEEKLY_REPORT_FILE, report, encoding="utf-8")
        print(f"[WEEKLY] Report written.")
    except Exception as e:
        print(f"[WEEKLY] Gemini API failed: {e}")
def main_loop():
    print("="*60)
    print("news_to_mt5_bridge_V104.py - Sniper_SMC_EA V1.04 Bridge (VPIN + Hurst)")
    print(f"Poll: {POLL_INTERVAL}s | Bias: {NEWS_BIAS_FILE}")
    print("="*60)
    if "INSERT_YOUR_OPENROUTER_KEY" in OPENROUTER_API_KEY: print("[WARN] OpenRouter key not configured.")
    if "INSERT_YOUR_GEMINI_KEY" in GEMINI_API_KEY: print("[WARN] Gemini key not configured.")
    last_event_title = ""
    last_weekly_check = ""
    last_bridge_send = 0.0
    work_queue = queue.Queue()
    vpin_engine = VPINEngine(bucket_size=500, ema_alpha=0.03)
    hurst_engine = HurstEngine(window=50, q=4, ema_alpha=0.05)
    tick_feed_file = MQL5_FILES / "tick_feed.txt"
    last_tick_mod = 0.0
    def vpin_hurst_worker():
        nonlocal last_tick_mod, last_bridge_send
        while True:
            try:
                if tick_feed_file.exists():
                    mod = tick_feed_file.stat().st_mtime
                    if mod > last_tick_mod:
                        last_tick_mod = mod
                        raw = tick_feed_file.read_text(encoding="ascii").strip()
                        parts = raw.split(",")
                        if len(parts) >= 2:
                            price = float(parts[0])
                            volume = float(parts[1])
                            vpin_engine.update(price, volume)
                            hurst_engine.update(price)
            except Exception:
                pass
            now = time.time()
            if now - last_bridge_send >= 5.0:
                last_bridge_send = now
                state = read_current_bridge_state()
                write_news_bias(state["bias"], vpin=vpin_engine.vpin, hurst=hurst_engine.hurst_ema)
            time.sleep(1.0)
    vh_thread = threading.Thread(target=vpin_hurst_worker, daemon=True)
    vh_thread.start()
    def api_worker():
        while True:
            job = work_queue.get()
            if job is None: break
            title = job["title"]
            try:
                bias = openrouter_analyze_news(title)
                print(f"[SENTIMENT] Bias: {bias:+.2f}")
                state = read_current_bridge_state()
                write_news_bias(bias, vpin=state["vpin"], hurst=state["hurst"])
            except Exception as e:
                print(f"[ERROR] Worker: {e}")
            work_queue.task_done()
    worker = threading.Thread(target=api_worker, daemon=True)
    worker.start()
    while True:
        now = datetime.now(timezone.utc)
        today_str = now.strftime("%Y-%m-%d")
        if now.weekday() == 5 and today_str != last_weekly_check:
            gemini_weekly_analysis()
            last_weekly_check = today_str
        event, used_fallback = get_latest_usd_news()
        if event and event["title"] and event["title"] != last_event_title:
            print(f"[NEWS] {event['title']}")
            work_queue.put({"title": event["title"]})
            last_event_title = event["title"]
        elif not event:
            state = read_current_bridge_state()
            if state["bias"] != 0.0:
                write_news_bias(0.0, vpin=state["vpin"], hurst=state["hurst"])
        time.sleep(POLL_INTERVAL)
def debug_openrouter():
    print("="*60)
    print("OPENROUTER DEBUG MODE")
    print("="*60)
    import socket, ssl
    key = OPENROUTER_API_KEY
    print(f"\n[1] Key: {key[:12]}...{key[-8:]}")
    try:
        ip = socket.gethostbyname("openrouter.ai")
        print(f"[2] DNS: {ip}")
        ctx = ssl.create_default_context()
        sock = socket.create_connection(("openrouter.ai", 443), timeout=10)
        ssock = ctx.wrap_socket(sock, server_hostname="openrouter.ai")
        print(f"[3] SSL: {ssock.version()}")
        ssock.close(); sock.close()
        url = "https://openrouter.ai/api/v1/chat/completions"
        payload = {"model": OPENROUTER_MODEL, "messages": [{"role": "user", "content": "Reply with just: OK"}], "temperature": 0.0, "max_tokens": 5}
        req = urllib.request.Request(url, data=json.dumps(payload).encode("utf-8"), headers={"Authorization": f"Bearer {key}", "Content-Type": "application/json"}, method="POST")
        with urllib.request.urlopen(req, timeout=15) as resp:
            print(f"[4] HTTP {resp.status} - OK")
            print(f"    Body: {resp.read().decode('utf-8')[:200]}")
        print("[RESULT] OpenRouter API: OK")
    except urllib.error.HTTPError as e:
        body = e.read().decode("utf-8", errors="replace")
        print(f"[4] HTTP {e.code}: {body[:300]}")
        print(f"[RESULT] OpenRouter API: FAILED (HTTP {e.code})")
    except Exception as e:
        print(f"[ERROR] {e}")
        print("[RESULT] OpenRouter API: FAILED")
    print("="*60)
if __name__ == "__main__":
    TRADING_BOT.mkdir(parents=True, exist_ok=True)
    if "--debug-openrouter" in sys.argv:
        debug_openrouter()
    elif "--weekly" in sys.argv:
        gemini_weekly_analysis()
    elif "--once" in sys.argv:
        event, _ = get_latest_usd_news()
        bias = openrouter_analyze_news(event["title"]) if event else 0.0
        print(f"Bias: {bias:+.2f}")
        write_news_bias(bias)
    else:
        main_loop()