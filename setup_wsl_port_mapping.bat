@echo off
setlocal enabledelayedexpansion

:: 检查管理员权限
net session >nul 2>&1
if %errorLevel% neq 0 (
    echo 错误: 此脚本需要管理员权限运行
    echo 请右键点击此脚本并选择"以管理员身份运行"
    pause
    exit /b 1
)

echo ================================
echo WSL端口映射自动设置脚本（修复版）
echo ================================
echo.

:: 获取WSL IP地址 - 使用多种方法确保可靠性
echo 正在获取WSL IP地址...

:: 方法1: 使用wsl hostname -I（去除多余空格）
for /f "tokens=1" %%i in ('wsl hostname -I 2^>nul') do (
    set WSL_IP=%%i
)

:: 如果方法1失败，尝试方法2: 通过wsl ip addr show eth0
if "%WSL_IP%"=="" (
    echo 尝试备用方法获取WSL IP...
    for /f "tokens=2 delims=/" %%i in ('wsl ip addr show eth0 ^| findstr "inet " ^| findstr -v "127.0.0.1" 2^>nul') do (
        set WSL_IP=%%i
        goto :ip_found
    )
)

:ip_found
:: 如果还是失败，让用户手动输入
if "%WSL_IP%"=="" (
    echo 无法自动获取WSL IP地址
    echo 请手动输入WSL IP地址（例如：192.168.0.11）
    set /p WSL_IP=WSL IP地址: 
)

:: 验证IP地址
if "%WSL_IP%"=="" (
    echo 错误: WSL IP地址为空
    pause
    exit /b 1
)

echo WSL IP地址: %WSL_IP%
echo.

:: 获取WSL中运行的服务端口 - 简化逻辑
echo 正在检查WSL中运行的服务端口...

:: 创建临时文件
set TEMP_FILE=%TEMP%\wsl_ports_%RANDOM%.txt

:: 获取监听端口，只关注TCP端口，排除系统端口
wsl "ss -tlnp | grep LISTEN | awk '{print $4}' | cut -d: -f2 | sort -n | uniq" > "%TEMP_FILE%" 2>nul

if not exist "%TEMP_FILE%" (
    echo 警告: 无法获取WSL端口信息，将使用默认端口3000
    set PORT_LIST=3000
    goto :setup_ports
)

:: 读取端口并过滤
set PORT_LIST=
set PORT_COUNT=0

for /f %%p in ('type "%TEMP_FILE%"') do (
    set PORT=%%p
    :: 只处理1024-65535范围的端口
    if !PORT! GTR 1024 if !PORT! LSS 65536 (
        echo 发现端口: !PORT!
        if "!PORT_LIST!"=="" (
            set PORT_LIST=!PORT!
        ) else (
            set PORT_LIST=!PORT_LIST! !PORT!
        )
        set /a PORT_COUNT+=1
    )
)

del "%TEMP_FILE%" >nul 2>&1

if %PORT_COUNT%==0 (
    echo 未发现用户服务端口，使用默认端口3000
    set PORT_LIST=3000
)

:setup_ports
echo.
echo 准备设置以下端口的映射: %PORT_LIST%
echo ================================
echo.

:: 为每个端口创建映射
for %%p in (%PORT_LIST%) do (
    set CURRENT_PORT=%%p
    echo 正在设置端口映射: !CURRENT_PORT! --^> %WSL_IP%:!CURRENT_PORT!
    
    :: 删除可能存在的旧规则
    netsh interface portproxy delete v4tov4 listenport=!CURRENT_PORT! listenaddress=0.0.0.0 >nul 2>&1
    netsh advfirewall firewall delete rule name="WSL Port !CURRENT_PORT!" >nul 2>&1
    
    :: 添加新的端口代理规则
    netsh interface portproxy add v4tov4 listenport=!CURRENT_PORT! listenaddress=0.0.0.0 connectport=!CURRENT_PORT! connectaddress=%WSL_IP%
    
    if !errorlevel! equ 0 (
        echo   ✓ 端口 !CURRENT_PORT! 映射成功
        
        :: 添加防火墙规则
        netsh advfirewall firewall add rule name="WSL Port !CURRENT_PORT!" dir=in action=allow protocol=TCP localport=!CURRENT_PORT! >nul 2>&1
        
        if !errorlevel! equ 0 (
            echo   ✓ 防火墙规则添加成功
        ) else (
            echo   ⚠ 防火墙规则添加失败，但端口映射已生效
        )
    ) else (
        echo   ✗ 端口 !CURRENT_PORT! 映射失败，错误代码: !errorlevel!
    )
    echo.
)

echo ================================
echo 映射设置完成！
echo ================================
echo.

:: 验证设置
echo 当前端口代理规则:
echo --------------------------------
netsh interface portproxy show v4tov4

echo.
echo 您现在可以通过以下方式访问WSL服务:
echo.

for %%p in (%PORT_LIST%) do (
    echo http://localhost:%%p
    echo http://127.0.0.1:%%p
)

echo.
echo 注意: 
echo - 如果WSL重启后IP地址发生变化，需要重新运行此脚本
echo - 如果端口映射失败，请确保WSL服务正在运行且端口正确监听
echo - 您也可以使用 setup_port_3000.bat 来单独设置3000端口
echo.

pause