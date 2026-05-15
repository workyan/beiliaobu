# Fastlane 使用说明

## 1. 前提

- 你已在 App Store Connect 手动创建 `备料簿`
- Xcode 中已配置可用的签名证书与 Provisioning Profile
- 你已生成 App Store Connect API Key

## 2. 配置环境变量

复制 `fastlane/.env.example` 为你自己的环境文件，至少补齐以下字段：

- `APP_STORE_CONNECT_KEY_ID`
- `APP_STORE_CONNECT_ISSUER_ID`
- `APP_STORE_CONNECT_KEY_CONTENT`
- `APP_STORE_CONNECT_TEAM_ID`
- `DEVELOPER_PORTAL_TEAM_ID`

如果 `APP_STORE_CONNECT_KEY_CONTENT` 放的是 base64 字符串，再将：

- `APP_STORE_CONNECT_KEY_IS_BASE64=1`

## 3. 常用命令

上传到 TestFlight：

```bash
fastlane ios beta
```

上传到 App Store Connect：

```bash
fastlane ios release
```

上传元数据：

```bash
fastlane ios metadata
```

提交审核并在通过后自动发布：

```bash
SUBMIT_FOR_REVIEW=1 AUTOMATIC_RELEASE=1 fastlane ios release
```

## 4. 版本控制

如需在上传时覆盖版本号，可临时指定：

```bash
APP_VERSION=1.1.1 APP_BUILD_NUMBER=3 fastlane ios beta
```
