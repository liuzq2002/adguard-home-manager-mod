## 简介

AdGuard Home Manager (Mod) 是基于 JGeek00/adguard-home-manager 修改的 AdGuard Home 模块管理器，适配 AdGuard Home For Android（Magisk / KernelSU）模块，自动读取模块随机端口并连接。

## 安装要求

- Android arm64-v8a 设备（本包仅包含 arm64 架构）
- 已安装并启用 AdGuard Home For Android 模块
- 已在 KernelSU / Magisk 中授予本应用 root 权限

## 主要功能

- 一键开启 / 暂停全部保护，支持 30 秒 / 1 分钟 / 10 分钟 / 1 小时 / 24 小时定时暂停
- 自动读取 /data/adb/agh/bin/AdGuardHome.yaml 中的管理端口并自动连接
- PROXY_URL 订阅链接配置（保存后立即生效）
- 通知栏快捷磁贴开关
- 日志、统计、DNS、DNS 重写等核心设置

## 正式版 v2.24.3

- 设置新增「模块与核心」分区：模块运行状态与自检、运行日志查看/清空、重载防火墙规则
- 自检显示模块管理地址、DNS NAT 接管、SNI 过滤、VPN 接管 / VPN 兼容防环路状态
- 分应用开关（应用白名单）：搜索已安装应用、多选后一次性写入模块白名单
- 清理广告与 SDK 缓存；恢复默认自定义规则（智能补全 / 完全重置）
- PROXY_URL 保存后立即生效，留空即清除
- 首页保护主卡片内嵌模块快捷操作：误杀排错、分应用开关、网络刷新
- 仅保留 en / zh 语言资源，移除冗余图标与多语言文件，清理约 3.5 万行死代码，包体更小

## 历史版本

- v2.24.2-rc.1：修复日志页放行不生效、重启后磁贴失效；升级 Flutter 3.47.5 / AGP 9.2.1 / Gradle 9.7.1；新增 DNS 强力模式与 SNI 日志
- v2.24.1-pre.2：清理未使用代码与构建优化，移除客户端列表、DHCP 等精简核心不支持的功能
- v2.24.0：全局 MIUIX 化、移除服务器版本校验、PROXY_URL 占位修复

## 下载

- adguard-home-manager-mod-v2.24.3.apk（arm64-v8a，约 8.16 MB）

## 许可证

Apache License 2.0，基于 JGeek00/adguard-home-manager 修改，修改版权归 liuzq2002。本项目为非官方客户端，与 AdGuard 官方无关。
