#!/usr/bin/env bash
# 简易网卡限速脚本

set -e
IFB=ifb0

setup_ifb() {
    modprobe ifb numifbs=1 2>/dev/null || true
    ip link add $IFB type ifb 2>/dev/null || true
    ip link set dev $IFB up 2>/dev/null || true
}

clear_tc() {
    local DEV=$1
    tc qdisc del dev $DEV root 2>/dev/null || true
    tc qdisc del dev $DEV ingress 2>/dev/null || true
    tc qdisc del dev $IFB root 2>/dev/null || true
    echo "已清理 $DEV 限速规则"
}

set_upload() {
    local DEV=$1 RATE=$2
    tc qdisc add dev $DEV root handle 1: htb default 30
    tc class add dev $DEV parent 1: classid 1:1 htb rate ${RATE}mbit ceil ${RATE}mbit
    tc class add dev $DEV parent 1:1 classid 1:30 htb rate ${RATE}mbit ceil ${RATE}mbit
    echo "已设置 $DEV 上行 ${RATE}Mbps"
}

set_download() {
    local DEV=$1 RATE=$2
    setup_ifb
    tc qdisc add dev $DEV ingress handle ffff:
    tc filter add dev $DEV parent ffff: protocol ip u32 match u32 0 0 action mirred egress redirect dev $IFB
    tc filter add dev $DEV parent ffff: protocol ipv6 u32 match u32 0 0 action mirred egress redirect dev $IFB
    tc qdisc add dev $IFB root handle 1: htb default 30
    tc class add dev $IFB parent 1: classid 1:1 htb rate ${RATE}mbit ceil ${RATE}mbit
    tc class add dev $IFB parent 1:1 classid 1:30 htb rate ${RATE}mbit ceil ${RATE}mbit
    echo "已设置 $DEV 下行 ${RATE}Mbps"
}

echo "============================="
echo "       简易网卡限速脚本"
echo "       yzzz 2025-09-16"
echo "============================="
echo "0) 恢复默认"
echo "1) 限制上下行"
echo "2) 限制上行"
echo "3) 限制下行"
read -p "选择: " MODE

NIC_LIST=($(ls /sys/class/net | grep -v -E "lo|ifb"))
echo "可用网卡: ${NIC_LIST[*]}"
read -p "网卡: " NIC

case $MODE in
    0) clear_tc $NIC ;;
    1) read -p "上行(Mbps): " UP; read -p "下行(Mbps): " DOWN; clear_tc $NIC; set_upload $NIC $UP; set_download $NIC $DOWN ;;
    2) read -p "上行(Mbps): " UP; clear_tc $NIC; set_upload $NIC $UP ;;
    3) read -p "下行(Mbps): " DOWN; clear_tc $NIC; set_download $NIC $DOWN ;;
    *) echo "无效选项"; exit 1 ;;
esac