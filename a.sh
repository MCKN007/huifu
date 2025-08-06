#!/bin/bash

# 确保脚本以root权限运行
if [ "$(id -u)" -ne 0 ]; then
    echo "请使用root权限运行此脚本 (sudo bash $0)"
    exit 1
fi

echo "=== 开始修复英伟达驱动问题 ==="

# 清除所有英伟达相关包
echo "=== 清除现有英伟达驱动 ==="
pacman -Rns nvidia* --noconfirm 2>/dev/null
pacman -Rns linux5*nvidia --noconfirm 2>/dev/null

# 确保开源驱动未被屏蔽
echo "=== 确保开源驱动未被屏蔽 ==="
sed -i '/blacklist nouveau/d' /etc/modprobe.d/blacklist.conf 2>/dev/null
rm -f /etc/modprobe.d/nvidia.conf 2>/dev/null

# 更新系统包数据库
echo "=== 更新系统包数据库 ==="
pacman -Syy

# 安装合适的英伟达驱动
echo "=== 安装英伟达驱动 ==="
mhwd -a pci nonfree 0300

# 重新生成initramfs
echo "=== 重新生成initramfs ==="
mkinitcpio -P

# 更新GRUB配置
echo "=== 更新GRUB配置 ==="
update-grub

echo "=== 修复完成，即将重启系统 ==="
echo "重启后应该可以正常进入系统"

# 询问用户是否立即重启
read -p "是否立即重启系统? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]
then
    reboot
fi
