# uni-app Android 项目

使用 Vue 3 + Vite，包含首页、设置页和昵称本地保存功能。

## 开发

需要 Node.js 18 或更新版本。

```sh
npm install
npm run dev:h5
```

浏览器访问终端打印的地址。

```sh
npm run build:h5
npm run build:app
```

H5 产物在 `dist/build/h5`。App 构建生成 `dist/build/app` 原生应用资源，APK 需要继续执行下面的原生打包流程。

## 打包 Android APK

1. 安装最新正式版 [HBuilderX](https://www.dcloud.io/hbuilderx.html)，包含 uni-app 编译和 App 开发组件。
2. 在 HBuilderX 中选择“文件 → 导入 → 从本地目录导入”，导入本项目根目录。
3. 打开 `src/manifest.json`，登录 DCloud 账号并获取 uni-app AppID，填写到 `appid`。当前留空，需使用自己的账号生成。
4. 修改应用名称、版本号，以及 Android 包名。当前示例包名为 `com.example.unistarter`，正式发布前替换为自己的包名。
5. 选择“发行 → 原生 App-云打包”，选择 Android，确认包名和签名设置。测试可使用界面提供的公共测试证书，正式发布使用自己的签名证书，并妥善保存证书与密码。
6. 提交打包，等待完成后通过 HBuilderX 提供的地址下载 APK，传到 Android 手机安装验证。

云打包需要联网和 DCloud 登录。打包服务的额度、收费及证书选项以当前 HBuilderX 界面为准。本项目未添加付费原生模块。

## 真机调试

Android 手机开启开发者选项和 USB 调试，通过 USB 连接电脑，在 HBuilderX 中选择“运行 → 运行到手机或模拟器”，选择 Android 设备。

## 项目文件

- `src/pages/index/index.vue` 为首页。
- `src/pages/settings/settings.vue` 为设置页。
- `src/pages.json` 配置页面和导航栏。
- `src/manifest.json` 配置应用和原生打包参数。

项目默认名称为“移动应用”，使用 Android API 23 起的配置，目标 API 35，并配置 ARM 32 位和 64 位架构。上架时按应用商店要求调整目标 API。
