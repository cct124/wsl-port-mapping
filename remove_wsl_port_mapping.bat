@echo off
setlocal enabledelayedexpansion

:: 检查管理员权限
net session >nul 2>&1
if %errorLevel% == 0 (
    echo 已获得管理员权限，继续执行...
) else (
    echo 错误: 此脚本需要管理员权限运行
    echo 请右键点击此脚本并选择"以管理员身份运行"
    pause
    exit /b 1
)

echo ================================
echo WSL端口映射清理脚本
echo ================================
echo.

:: 显示当前的端口代理规则
echo 当前端口代理规则:
echo --------------------------------
netsh interface portproxy show v4tov4

echo.
set /p CONFIRM=是否要删除所有WSL相关的端口映射规则？(y/N): 

if /i not "%CONFIRM%"=="y" if /i not "%CONFIRM%"=="yes" (
    echo 操作已取消
    pause
    exit /b 0
)

echo.
echo 正在删除端口代理规则...
echo.

:: 获取所有端口代理规则并删除
set RULE_COUNT=0

for /f "skip=4 tokens=1,2,3,4" %%a in ('netsh interface portproxy show v4tov4 2^>nul') do (
    if not "%%a"=="" if not "%%a"=="Listen" (
        set LISTEN_PORT=%%b
        set CONNECT_ADDRESS=%%d
        
        :: 删除端口代理规则
        echo 正在删除端口映射: !LISTEN_PORT! --^> !CONNECT_ADDRESS!
        netsh interface portproxy delete v4tov4 listenport=!LISTEN_PORT! listenaddress=0.0.0.0
        
        if !errorlevel! equ 0 (
            echo   ✓ 端口 !LISTEN_PORT! 映射删除成功
            set /a RULE_COUNT+=1
        ) else (
            echo   ✗ 端口 !LISTEN_PORT! 映射删除失败
        )
        
        :: 删除对应的防火墙规则
        netsh advfirewall firewall delete rule name="WSL Port !LISTEN_PORT!" >nul 2>&1
        if !errorlevel! equ 0 (
            echo   ✓ 防火墙规则删除成功
        )
        echo.
    )
)

:: 如果没有通过循环删除规则，尝试删除所有规则
if %RULE_COUNT%==0 (
    echo 尝试删除所有端口代理规则...
    
    :: 获取WSL IP地址范围内的规则
    for /f "tokens=*" %%i in ('wsl hostname -I 2^>nul') do set WSL_IP=%%i
    set WSL_IP=%WSL_IP: =%
    
    if not "%WSL_IP%"=="" (
        echo 目标WSL IP: %WSL_IP%
        
        :: 删除指向该IP的所有规则
        for /l %%p in (1024,1,65535) do (
            netsh interface portproxy delete v4tov4 listenport=%%p listenaddress=0.0.0.0 >nul 2>&1
            netsh advfirewall firewall delete rule name="WSL Port %%p" >nul 2>&1
        )
        
        echo 已尝试清理所有可能的端口映射规则
    ) else (
        echo 警告: 无法获取WSL IP地址，可能存在残留规则
    )
)

:: 删除常见的WSL防火墙规则
echo.
echo 正在清理WSL相关防火墙规则...
netsh advfirewall firewall delete rule name="WSL" >nul 2>&1
netsh advfirewall firewall delete rule name="WSL Port" >nul 2>&1

:: 使用通配符删除所有WSL端口相关规则
for /l %%p in (3000,1,9999) do (
    netsh advfirewall firewall delete rule name="WSL Port %%p" >nul 2>&1
)

echo ✓ 防火墙规则清理完成
echo.

echo ================================
echo 清理完成！
echo ================================
echo.

echo 当前剩余的端口代理规则:
echo --------------------------------
netsh interface portproxy show v4tov4

echo.
echo 如果上面显示为空或只有非WSL相关规则，说明清理成功
echo.

:: 可选：重置所有端口代理规则（谨慎使用）
echo.
set /p RESET_ALL=是否要重置所有端口代理规则？这将删除所有端口映射（包括非WSL相关的）(y/N): 

if /i "%RESET_ALL%"=="y" if /i "%RESET_ALL%"=="yes" (
    echo.
    echo 正在重置所有端口代理规则...
    netsh interface portproxy reset
    echo ✓ 所有端口代理规则已重置
)

echo.
pause