# RounderLS

A little tweak to make your LockScreen rounder !

## 说明

纯功能版：只给锁屏背景视图贴连续圆角，圆角半径固定为上游默认值 `39.0`，不提供设置面板与可调选项。

- 仅注入 `SpringBoard`
- 无设置页、无偏好读写、无额外框架依赖
- 挂钩函数运行时 dlsym 解析，不硬链接 CydiaSubstrate 框架（适配 roothide 隐根环境）

安装后注销一次生效。
