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
3. 打开 `src/manifest.json`，确认 uni-app AppID 为 `__UNI__9773653`，并登录拥有该应用的 DCloud 账号。
4. 修改应用名称、版本号，以及 Android 包名。当前示例包名为 `com.example.unistarter`，正式发布前替换为自己的包名。
5. 选择“发行 → 原生 App-云打包”，选择 Android，确认包名和签名设置。测试可使用界面提供的公共测试证书，正式发布使用自己的签名证书，并妥善保存证书与密码。
6. 提交打包，等待完成后通过 HBuilderX 提供的地址下载 APK，传到 Android 手机安装验证。

云打包需要联网和 DCloud 登录。打包服务的额度、收费及证书选项以当前 HBuilderX 界面为准。本项目未添加付费原生模块。

## 真机调试

Android 手机开启开发者选项和 USB 调试，通过 USB 连接电脑，在 HBuilderX 中选择“运行 → 运行到手机或模拟器”，选择 Android 设备。

## 项目文件

- `src/pages/index/index.vue` 为首页。
- `src/pages/map/index.nvue` 为 Android 高德原生地图、路线方案和内嵌导航页面，同名 `index.vue` 提供浏览器运行提示。
- `src/pages.json` 配置页面和导航栏。
- `src/manifest.json` 配置应用和原生打包参数。

项目默认名称为“移动应用”，使用 Android API 23 起的配置，目标 API 35。当前仅打包 `arm64-v8a` 架构以减少高德原生 SDK 带来的安装包体积，适用于 64 位 Android 设备。如需支持 32 位设备，可在 `src/manifest.json` 的 `abiFilters` 中加入 `armeabi-v7a` 并重新评估包体大小。上架时按应用商店要求调整目标 API。

## 高德插件接入状态

地图页已按 [pow-amapall 官方示例](https://ext.dcloud.net.cn/plugin?id=16872) 编写调用代码。`src/uni_modules/pow-amapall` 已从本机官方示例项目复制完整的 2.8.2 插件包。Android 端需要完成当前 AppID 的试用或授权，并打包自定义基座后进行真机验证。

1. 登录 DCloud 插件市场，为当前项目的 AppID 开通插件试用或使用已有授权。复制插件文件后仍需完成授权流程。
2. 插件位于 `src/uni_modules/pow-amapall`。本项目使用 `src` 作为源码目录，页面引用路径为 `@/uni_modules/pow-amapall`。
3. 在 `src/manifest.json` 填写自己的 DCloud AppID，在 Android 打包界面确定包名和签名证书 SHA1。
4. 在高德开放平台创建 Android Key，绑定同一包名和 SHA1，填写到 `src/config/amap.js` 的 `android` 字段。
5. 使用 HBuilderX 打包包含该 UTS 插件的 Android 自定义基座，选择该基座运行到真机。
6. 首页进入 Android 地图后，页面自动申请定位并加载当前位置地图。首次使用需确认位置服务说明及系统定位权限。起点默认使用当前位置，起点和终点输入框均支持自动搜索下拉列表，选择结果后使用其精确坐标。
7. 点击“生成路线方案”，插件返回可用驾车路线，点击方案卡片选择，地图高亮对应路线。点击“按所选路线开始导航”，页面通过 `pow-amap-navi` 载入同一个原生路线 ID，再调用 `startGPSNavi` 启动真实 GPS 导航。页面持续显示路名、剩余距离、剩余时间、速度和实时经纬度，支持结束导航和返回键退出。导航失败或结束后重新生成方案。

`pages/map/index` 路由在 Android 上优先使用同名 `index.nvue` 承载插件原生组件，H5 上使用 `index.vue` 显示运行提示。UTS 兼容模式的原生组件需要 nvue 渲染，原生定位、路线复用和导航交互需在包含 `pow-amapall` 的 Android 自定义基座或 APK 中验证。

## H5 高德地图

`src/pages/H5Map/index.vue` 使用高德官方 JS API 2.0 和官方加载器。分别输入起点、终点，在输入框下方的搜索列表中选择具体地点，再点击“规划路线”。页面展示驾车路线、距离和预计用时，点击“确认导航”后在当前页面开始实时位置引导。修改地点文字后需重新选择搜索结果。

在高德开放平台申请 **Web 端（JS API）** Key 和对应安全密钥 `securityJsCode`。在项目根目录创建 `.env.local`，按 `.env.example` 填写以下内容，然后重启开发服务。

```dotenv
VITE_AMAP_WEB_KEY=你的Web端Key
VITE_AMAP_WEB_SECURITY_CODE=对应的securityJsCode
```

运行 `npm run dev:h5`，从首页点击“进入H5地图”，或访问 `/#/pages/H5Map/index`。在高德控制台按实际访问域名配置白名单。搜索范围为全国，可在关键词中加入城市名称提高匹配准确度。

地图默认中心为北京。页内实时位置引导需要 HTTPS 或 localhost 和浏览器定位授权，并保持页面在前台。页面将浏览器 GPS 转换为高德 GCJ-02 坐标，匹配道路后更新行驶指引、剩余距离和预计用时，支持浏览器语音播报。实际位置偏离规划路线时会以当前位置到终点重新规划。定位精度不足或信号中断时显示定位状态，连续确认接近路线终点后结束导航，也可点击“结束导航”主动停止定位。

该功能基于 JS API 算路结果和浏览器定位实现，定位频率、精度及语音能力取决于设备与浏览器，真实道路导航需使用手机进行实测。
