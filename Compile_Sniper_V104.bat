@echo off
title Sniper_SMC_EA V1.04 Compiler
echo Compiling Sniper_SMC_EA V1.04...
echo.
"C:\Program Files\MetaTrader 5\MetaEditor64.exe" /compile:"C:\Users\DELL\AppData\Roaming\MetaQuotes\Terminal\D0E8209F77C8CF37AD8BF550E51FF075\MQL5\Experts\Sniper_SMC_EA_V1.04.mq5" /log:"%USERPROFILE%\Desktop\compile_v104_log.txt"
echo.
echo Done. Check compile_v104_log.txt on Desktop for results.
echo 0 errors, 0 warnings = ready to deploy.
pause