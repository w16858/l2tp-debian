#!/bin/bash
# 一键安装 L2TP/IPsec VPN（Debian 11）
# Author: ChatGPT

# ----------- 配置区 ------------
VPN_USER="vpnuser"
VPN_PASS="MyStrongPass123"
VPN_PSK="MySecretPSK"
VPN_IP_RANGE_START="10.0.0.100"
VPN_IP_RANGE_END="10.0.0.200"
VPN_LOCAL_IP="10.0.0.1"
INTERFACE="eth0"   # 公网出口网卡，请根据实际修改
# --------------------------------

echo "更新系统..."
apt update && apt upgrade -y

echo "安装必要组件..."
apt install -y strongswan xl2tpd ppp lsof iptables-persistent

echo "配置 IPsec (strongSwan)..."
cat >/etc/ipsec.conf <<EOF
config setup
    uniqueids=never

conn L2TP-PSK
    keyexchange=ikev1
    authby=psk
    type=transport
    left=%any
    leftprotoport=17/1701
    right=%any
    rightprotoport=17/%any
    auto=add
EOF

cat >/etc/ipsec.secrets <<EOF
: PSK "$VPN_PSK"
EOF

echo "配置 xl2tpd..."
cat >/etc/xl2tpd/xl2tpd.conf <<EOF
[global]
ipsec saref = yes

[lns default]
ip range = $VPN_IP_RANGE_START-$VPN_IP_RANGE_END
local ip = $VPN_LOCAL_IP
require chap = yes
refuse pap = yes
require authentication = yes
name = L2TP-VPN
ppp debug = yes
pppoptfile = /etc/ppp/options.xl2tpd
length bit = yes
EOF

echo "配置 PPP options..."
cat >/etc/ppp/options.xl2tpd <<EOF
require-mschap-v2
ms-dns 8.8.8.8
ms-dns 8.8.4.4
asyncmap 0
auth
crtscts
lock
hide-password
modem
debug
name l2tp
proxyarp
lcp-echo-interval 30
lcp-echo-failure 4
EOF

echo "添加 VPN 用户..."
cat >/etc/ppp/chap-secrets <<EOF
$VPN_USER  l2tpvpn  $VPN_PASS  *
EOF

echo "开启 IP 转发..."
sed -i '/net.ipv4.ip_forward/d' /etc/sysctl.conf
echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf
sysctl -p

echo "配置防火墙..."
iptables -t nat -A POSTROUTING -s 10.0.0.0/24 -o $INTERFACE -j MASQUERADE
iptables -A INPUT -p udp --dport 500 -j ACCEPT
iptables -A INPUT -p udp --dport 4500 -j ACCEPT
iptables -A INPUT -p udp --dport 1701 -j ACCEPT

netfilter-persistent save

echo "启动服务..."
systemctl restart strongswan
systemctl enable strongswan
systemctl restart xl2tpd
systemctl enable xl2tpd

echo "安装完成！"
echo "VPN 用户: $VPN_USER"
echo "VPN 密码: $VPN_PASS"
echo "IPSec PSK: $VPN_PSK"
echo "请使用 L2TP/IPSec VPN 客户端连接服务器。"
