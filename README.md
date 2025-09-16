# 添加端口代理
netsh interface portproxy add v4tov4 listenport=3000 listenaddress=0.0.0.0 connectport=3000 connectaddress=192.168.0.11

# 添加防火墙规则
netsh advfirewall firewall add rule name="WSL Port 3000" dir=in action=allow protocol=TCP localport=3000

# 验证设置
netsh interface portproxy show v4tov4
netsh advfirewall firewall show rule name="WSL Port 3000"