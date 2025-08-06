#!/bin/bash

# 确保以root权限运行
if [ "$(id -u)" -ne 0 ]; then
    echo "请使用root权限运行此脚本: sudo bash $0"
    exit 1
fi

# 定义颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${YELLOW}=== 开始为Manjaro 6.12内核安装NVIDIA驱动 ===${NC}"

# 1. 彻底清理现有驱动
echo -e "\n${YELLOW}=== 清理现有显卡驱动 ===${NC}"
# 停止图形服务
if systemctl is-active --quiet lightdm; then
    systemctl stop lightdm
elif systemctl is-active --quiet gdm; then
    systemctl stop gdm
elif systemctl is-active --quiet sddm; then
    systemctl stop sddm
fi

# 卸载所有NVIDIA相关包
pacman -Rnsdd nvidia* linux[0-9]*-nvidia nvidia-utils lib32-nvidia-utils --noconfirm 2>/dev/null

# 清理配置文件
rm -rf /etc/X11/xorg.conf.d/*nvidia*.conf /etc/X11/xorg.conf 2>/dev/null
rm -rf /etc/modprobe.d/nvidia.conf /etc/modprobe.d/blacklist-nouveau.conf 2>/dev/null

# 移除开源驱动
pacman -Rnsdd xf86-video-nouveau --noconfirm 2>/dev/null

# 2. 更新系统并安装必要依赖
echo -e "\n${YELLOW}=== 更新系统并安装依赖 ===${NC}"
pacman -Syu --noconfirm
pacman -S --noconfirm linux612-nvidia nvidia-utils lib32-nvidia-utils nvidia-settings opencl-nvidia lib32-opencl-nvidia

# 3. 配置NVIDIA驱动
echo -e "\n${YELLOW}=== 配置NVIDIA驱动 ===${NC}"

# 创建模块配置
tee /etc/modprobe.d/nvidia.conf << EOF
blacklist nouveau
blacklist rivafb
blacklist nvidiafb
blacklist rivatv
blacklist amdgpu
options nvidia-drm modeset=1
options nvidia "NVreg_DynamicPowerManagement=0x02"
EOF

# 创建Xorg配置
tee /etc/X11/xorg.conf.d/10-nvidia.conf << EOF
Section "Module"
    Load "modesetting"
EndSection

Section "Device"
    Identifier "NVIDIA Card"
    Driver "nvidia"
    VendorName "NVIDIA Corporation"
    BusID "PCI:1:0:0"
    Option "AllowEmptyInitialConfiguration"
    Option "PrimaryGPU" "yes"
EndSection
EOF

# 4. 配置混合显卡（针对你的双显卡配置）
echo -e "\n${YELLOW}=== 配置混合显卡支持 ===${NC}"
pacman -S --noconfirm nvidia-prime optimus-manager

# 5. 更新GRUB和启动镜像
echo -e "\n${YELLOW}=== 更新系统配置 ===${NC}"
# 备份并修改GRUB配置
cp /etc/default/grub /etc/default/grub.bak_nvidia
sed -i 's/GRUB_CMDLINE_LINUX_DEFAULT="[^"]*"/GRUB_CMDLINE_LINUX_DEFAULT="quiet splash nvidia-drm.modeset=1 acpi_backlight=vendor"/' /etc/default/grub

# 更新GRUB
if [ -d /sys/firmware/efi ]; then
    grub-mkconfig -o /boot/grub/grub.cfg
else
    grub-mkconfig -o /boot/grub/grub.cfg
fi

# 重新生成initramfs
mkinitcpio -P

echo -e "\n${GREEN}=== NVIDIA驱动安装完成 ===${NC}"
echo "已安装适用于6.12内核的完整NVIDIA驱动套件，包括："
echo "- 显卡驱动核心组件"
echo "- 实用工具和设置程序"
echo "- 混合显卡支持"
echo "- OpenCL计算支持"

read -p "是否立即重启系统以应用更改? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo -e "${YELLOW}重启中...${NC}"
    reboot
fi
