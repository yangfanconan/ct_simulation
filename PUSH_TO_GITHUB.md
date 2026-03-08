# 🚀 推送到 GitHub 指南

## 当前状态

✅ 本地 Git 仓库已初始化
✅ 代码已提交（2 个 commits）
✅ 远程仓库已配置：`https://github.com/yangfanconan/ct_simulation.git`
⚠️ 网络连接问题，无法直接推送

---

## 方案一：使用 GitHub Desktop（推荐）

1. **下载 GitHub Desktop**
   - 访问：https://desktop.github.com/
   - 下载并安装

2. **添加本地仓库**
   - 打开 GitHub Desktop
   - File → Add Local Repository
   - 选择文件夹：`/Users/yangfan/我为人人/ct_simulation`
   - 点击 "Add Repository"

3. **推送到 GitHub**
   - 点击右上角 "Publish repository"
   - 确认名称：`ct_simulation`
   - 点击 "Publish"

---

## 方案二：使用命令行（需要良好网络）

### 检查网络

```bash
# 测试 GitHub 连接
ping github.com

# 如果无法连接，尝试以下方法：
# 1. 检查代理设置
# 2. 切换网络环境
# 3. 使用手机热点
```

### 推送代码

```bash
cd /Users/yangfan/我为人人/ct_simulation

# 如果之前配置了代理，可能需要取消
git config --global --unset http.proxy
git config --global --unset https.proxy

# 推送代码
git push -u origin main

# 如果遇到 SSL 错误
git config --global http.sslVerify false
git push -u origin main
```

---

## 方案三：使用 SSH（更稳定）

### 1. 生成 SSH 密钥

```bash
# 生成新的 SSH 密钥
ssh-keygen -t ed25519 -C "your_email@example.com"

# 按回车接受默认位置
# 输入密码短语（可选）
```

### 2. 添加 SSH 密钥到 GitHub

```bash
# 复制公钥
cat ~/.ssh/id_ed25519.pub | pbcopy

# 访问：https://github.com/settings/keys
# 点击 "New SSH key"
# 粘贴公钥，保存
```

### 3. 更改远程仓库为 SSH

```bash
cd /Users/yangfan/我为人人/ct_simulation

# 移除 HTTPS 远程
git remote remove origin

# 添加 SSH 远程
git remote add origin git@github.com:yangfanconan/ct_simulation.git

# 推送
git push -u origin main
```

---

## 方案四：使用 Gitee（国内镜像）

如果 GitHub 访问困难，可以考虑 Gitee：

### 1. 在 Gitee 创建仓库

访问：https://gitee.com/new
- 仓库名：ct_simulation
- 公开/私有：自选

### 2. 推送到 Gitee

```bash
cd /Users/yangfan/我为人人/ct_simulation

# 添加 Gitee 远程
git remote add gitee https://gitee.com/yangfanconan/ct_simulation.git

# 推送到 Gitee
git push -u gitee main
```

### 3. 同步到 GitHub（可选）

网络恢复后，可以从 Gitee 同步到 GitHub。

---

## 验证推送

推送成功后，访问：
https://github.com/yangfanconan/ct_simulation

应该看到：
- ✅ 所有文件已上传
- ✅ README 正确显示
- ✅ 提交历史：2 commits

---

## 常见问题

### Q: "Failed to connect to github.com port 443"
**A**: 网络问题，尝试：
- 切换网络（手机热点）
- 使用 SSH 代替 HTTPS
- 使用代理
- 使用 Gitee 镜像

### Q: "SSL certificate problem"
**A**: 
```bash
git config --global http.sslVerify false
```

### Q: "Authentication failed"
**A**: 
- 使用 Personal Access Token 代替密码
- 访问：https://github.com/settings/tokens
- 生成新 token（勾选 repo 权限）
- 使用 token 作为密码

---

## 推送后的操作

### 1. 设置仓库信息

访问仓库 Settings：
- Description: "CT Scanning Simulation & Algorithm Verification System"
- Website: （可选）
- Topics: `ct-simulation`, `godot-engine`, `medical-imaging`, `python`

### 2. 启用 GitHub Actions

- 点击 Actions 标签
- 确认 CI 流水线已配置
- 首次推送会自动运行测试

### 3. 设置 GitHub Pages（可选）

- Settings → Pages
- Source: main branch → /docs
- Save

---

## 联系支持

如有问题：
- GitHub Docs: https://docs.github.com/
- Gitee Docs: https://gitee.com/help

**祝推送成功！** 🎉
