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
- `src/pages/map/index.vue` 为高德地图、定位和驾车导航入口。
- `src/pages.json` 配置页面和导航栏。
- `src/manifest.json` 配置应用和原生打包参数。

项目默认名称为“移动应用”，使用 Android API 23 起的配置，目标 API 35，并配置 ARM 32 位和 64 位架构。上架时按应用商店要求调整目标 API。

## 高德插件接入状态

地图页已按 [pow-amapall 官方示例](https://ext.dcloud.net.cn/plugin?id=16872) 编写调用代码。`src/uni_modules/pow-amapall` 已从本机官方示例项目复制完整的 2.8.2 插件包。Android 端需要完成当前 AppID 的试用或授权，并打包自定义基座后进行真机验证。

1. 登录 DCloud 插件市场，为当前项目的 AppID 开通插件试用或使用已有授权。复制插件文件后仍需完成授权流程。
2. 插件位于 `src/uni_modules/pow-amapall`。本项目使用 `src` 作为源码目录，页面引用路径为 `@/uni_modules/pow-amapall`。
3. 在 `src/manifest.json` 填写自己的 DCloud AppID，在 Android 打包界面确定包名和签名证书 SHA1。
4. 在高德开放平台创建 Android Key，绑定同一包名和 SHA1，填写到 `src/config/amap.js` 的 `android` 字段。
5. 使用 HBuilderX 打包包含该 UTS 插件的 Android 自定义基座，选择该基座运行到真机。
6. 首页点击“进入地图”，然后点击“启用地图”，同意启用后展示地图。默认地图中心为北京。起点默认使用“我的位置”，也可以搜索出发地。点击终点搜索目的地，可填写城市缩小范围，点击搜索结果确认地点。
7. 点击“规划路线并导航”，页面将起点和终点的真实 GCJ-02 坐标交给高德原生路线规划页，在规划页选择路线并开始驾车语音导航。使用“我的位置”作为起点时，每次发起导航都会重新申请定位并更新起点。还可以交换已选起终点。

`pages/map/index` 在 H5 中显示原生端运行提示，该页插件功能需在 Android 自定义基座或 APK 中验证。导航使用插件提供的原生路线规划页面。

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
