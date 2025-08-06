#!/bin/bash
# 脚本功能：彻底清理显卡驱动残留，安装适配的开源驱动并修复系统启动

# 检查是否以root权限运行
if [ "$(id -u)" -ne 0 ]; then
    echo "错误：请使用root权限运行脚本（sudo ./fix-display.sh）"
    exit 1
fi

# 定义颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # 无颜色

echo -e "${YELLOW}=== 开始Manjaro显卡驱动修复流程 ===${NC}"

# 1. 安全模式启动准备（防止进程占用）
echo -e "\n${YELLOW}=== 关闭图形界面服务 ===${NC}"
if systemctl is-active --quiet lightdm; then
    systemctl stop lightdm
elif systemctl is-active --quiet gdm; then
    systemctl stop gdm
elif systemctl is-active --quiet sddm; then
    systemctl stop sddm
fi

# 2. 彻底清理所有显卡驱动残留
echo -e "\n${YELLOW}=== 清理所有显卡相关驱动 ===${NC}"
# 强制卸载英伟达驱动包
pacman -Rnsdd nvidia* linux[0-9]*-nvidia nvidia-utils lib32-nvidia-utils --noconfirm 2>/dev/null
# 清理配置文件
rm -rf /etc/X11/xorg.conf.d/*nvidia*.conf /etc/X11/xorg.conf 2>/dev/null
rm -rf /etc/modprobe.d/nvidia.conf /etc/modprobe.d/blacklist-nouveau.conf 2>/dev/null
# 清理缓存的驱动模块
rmmod nvidia 2>/dev/null
rmmod nvidia_modeset 2>/dev/null
rmmod nvidia_uvm 2>/dev/null
rmmod nvidia_drm 2>/dev/null

# 3. 安装开源驱动及依赖
echo -e "\n${YELLOW}=== 安装开源nouveau驱动套件 ===${NC}"
# 更新系统包列表
pacman -Syy --noconfirm
# 安装核心驱动
pacman -S --noconfirm xf86-video-nouveau mesa lib32-mesa mesa-demos
# 安装显示服务依赖
pacman -S --noconfirm xorg-server xorg-apps xorg-xinit xorg-twm xterm

# 4. 配置开源驱动加载
echo -e "\n${YELLOW}=== 配置nouveau驱动加载规则 ===${NC}"
# 创建驱动配置文件
tee /etc/modprobe.d/nouveau.conf << EOF
options nouveau modeset=1
options nouveau noaccel=0
EOF

# 5. 修复Xorg显示配置
echo -e "\n${YELLOW}=== 生成基础Xorg配置 ===${NC}"
# 创建通用显示配置
tee /etc/X11/xorg.conf.d/20-display.conf << EOF
Section "Device"
    Identifier "Card0"
    Driver "nouveau"
    Option "AccelMethod" "glamor"
    Option "DRI" "3"
EndSection

Section "Screen"
    Identifier "Screen0"
    Device "Card0"
    DefaultDepth 24
    SubSection "Display"
        Depth 24
        Modes "1024x768" "800x600"  # 兼容模式分辨率
    EndSubSection
EndSection
EOF

# 6. 优化GRUB启动参数
echo -e "\n${YELLOW}=== 调整GRUB启动参数 ===${NC}"
# 备份原配置
cp /etc/default/grub /etc/default/grub.bak_$(date +%F)
# 替换启动参数（移除冲突参数，添加兼容参数）
sed -i \
    -e 's/ nomodeset//g' \
    -e 's/ nvidia-drm.modeset=0//g' \
    -e 's/"quiet splash"/"quiet splash nouveau.modeset=1 i915.modeset=1 video=vesafb:off"/' \
    /etc/default/grub

# 更新GRUB配置
if [ -d /sys/firmware/efi ]; then
    grub-mkconfig -o /boot/grub/grub.cfg  # UEFI系统
else
    grub-mkconfig -o /boot/grub/grub.cfg  # BIOS系统
fi

# 7. 重新生成系统启动镜像
echo -e "\n${YELLOW}=== 重新生成initramfs ===${NC}"
mkinitcpio -P

# 8. 重启确认
echo -e "\n${GREEN}=== 修复操作已完成 ===${NC}"
echo "脚本已执行以下操作："
echo "- 彻底清理了英伟达驱动残留"
echo "- 安装了开源nouveau驱动及依赖"
echo "- 配置了兼容模式的显示参数"
echo "- 优化了启动参数以避免黑屏"

read -p "是否立即重启系统？(y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo -e "${YELLOW}重启中...请等待系统启动${NC}"
    reboot
else
    echo -e "${YELLOW}请稍后手动重启系统以应用更改${NC}"
fi
