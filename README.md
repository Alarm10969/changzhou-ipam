# IP 资源管理系统

V031（3.15.0）用于维护机构、网点、设备和地址池，支持 IP 申请、审批、分配、释放以及存量台账导入。网点目录可以登记两条线路，导入前可预览变更。IPv4 和 IPv6 计算器可独立使用。

## 构建与测试

开发机需安装 Python 3 和支持 `--release 11` 的 JDK。构建使用 `backend/lib` 内的依赖并校验 SHA-256。在项目根目录运行以下命令。

```sh
python3 scripts/build-portable.py --test --http-test --package
```

使用 `--java-home /path/to/jdk` 可选择 JDK。生成的 ZIP 位于 `deliverables/`。只修改计算器时，可使用 Node.js 单独运行其回归测试。

```sh
node scripts/test-ip-calculator.js
node scripts/test-ipv6-calculator.js
```

## 启动与初始化

将发布包解压至目标主机，在解压目录执行以下命令。部署脚本面向配备 Java 11 或更高版本的麒麟 ARM64 Linux。

```sh
sh deploy/configure.sh
sh deploy/start-stage1.sh
```

仅在本机试用时，配置监听地址为 `127.0.0.1`。默认端口为 `18080`。首次启动按终端提示设置管理员凭据，随后在浏览器登录，完成密码变更并按初始化向导设置机构、网点、地址规划和设备类型。示例地址仅供演示，部署时应按实际环境填写。停止服务可执行 `sh deploy/stop-stage1.sh`。

数据库、配置、导入文件和备份由部署方保管。升级已有实例前先备份数据库，再使用副本核验迁移与登录。
