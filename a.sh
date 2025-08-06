#!/bin/bash
set -e

# 1. 环境检测（确保 root & 6.12 内核）
if [ "$(id -u)" -ne 0 ]; then echo "需 root 权限：sudo $0"; exit 1; fi
if uname -r | grep -qv "6.12"; then echo "仅适配 6.12 内核，当前内核：$(uname -r)"; exit 1; fi

# 2. 暴力清理所有驱动残留
echo "=== 暴力清理驱动残留 ==="
pacman -Rnsdd nvidia* linux612-nvidia nvidia-utils lib32-nvidia-utils --noconfirm &>/dev/null
rm -rf /etc/X11/xorg.conf.d/* /etc/modprobe.d/nvidia* /usr/lib/modules/6.12*/extramodules/nvidia* &>/dev/null

# 3. 安装内核匹配的官方驱动（手动指定 550 系列，适配 40 系显卡）
echo "=== 安装官方驱动（550 系列） ==="
mhwd -r pci video-nvidia &>/dev/null # 先删 mhwd 残留
pacman -S --noconfirm linux612-nvidia-550xx nvidia-utils-550xx lib32-nvidia-utils-550xx

# 4. 修复 initramfs & GRUB（强制覆盖配置）
echo "=== 修复启动环境 ==="
echo "blacklist nouveau" > /etc/modprobe.d/blacklist-nouveau.conf
mkinitcpio -P &>/dev/null
sed -i 's/^GRUB_CMDLINE_LINUX_DEFAULT.*/GRUB_CMDLINE_LINUX_DEFAULT="quiet splash nvidia-drm.modeset=1"/' /etc/default/grub
grub-mkconfig -o /boot/grub/grub.cfg &>/dev/null

# 5. 双显卡热修复（针对 AMD+NVIDIA 混合架构）
echo "=== 双显卡兼容补丁 ==="
pacman -S --noconfirm optimus-manager
cat > /etc/optimus-manager/optimus-manager.conf <<EOF
[optimus]
switching=none
pci_power_control=yes
pci_remove=yes
pci_reset=function_level
EOF

# 6. 强制重启（最后一搏）
echo "=== 修复完成，强制重启 ==="
echo "若仍黑屏，开机按 E 编辑 GRUB，删除 'quiet splash' 替换为 'nomodeset' 临时启动"
read -p "是否立即重启？(y/n): " ans
if [[ $ans == "y" ]]; then reboot; fi
