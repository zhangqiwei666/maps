# pow-amapall

## 插件选型

| 地图厂商 | 插件 | uni-app | uni-app x | 鸿蒙 | 插件市场 |
| --- | --- | --- | --- | --- | --- |
| 百度 | `pow-bmapx` | 支持 | 支持 | 不支持 | [查看插件](https://ext.dcloud.net.cn/plugin?id=26525) |
| 高德 | `pow-amapall` | 支持 | 支持 | 支持 | [查看插件](https://ext.dcloud.net.cn/plugin?id=16872) |
| 高德 | `pow-amapx` | 不支持 | 支持 | 支持 | [查看插件](https://ext.dcloud.net.cn/plugin?id=26117) |
| 腾讯 | `pow-tencentmap` | 支持 | 支持 | 不支持 | [查看插件](https://ext.dcloud.net.cn/plugin?id=27671) |
| 腾讯 | `pow-tmapx` | 不支持 | 支持 | 支持 | [查看插件](https://ext.dcloud.net.cn/plugin?id=26300) |
| 谷歌 | `pow-googlemap` | 支持 | 支持 | 不支持 | [查看插件](https://ext.dcloud.net.cn/plugin?id=27131) |

## 版本说明

- 老版本项目在接入、升级或新增功能前，请先确认当前工程使用的是哪一套原生 SDK，再选择对应的插件版本。
- 如果现有功能还不够，或者需要新增能力，可以在插件市场页面点击 `进入交流群` 联系沟通。
- 只要原生 SDK 已经提供对应能力，插件内都可以继续支持和扩展实现。

### 开发文档
[UTS 语法](https://uniapp.dcloud.net.cn/tutorial/syntax-uts.html)
[UTS API插件](https://uniapp.dcloud.net.cn/plugin/uts-plugin.html)
[UTS 组件插件](https://uniapp.dcloud.net.cn/plugin/uts-component.html)
[Hello UTS](https://gitcode.net/dcloud/hello-uts)

### 本插件已支持鸿蒙 + 安卓 + iOS，同时支持 uni-app 与 uni-app x

如仅需 uni-app x 且更偏鸿蒙原生组件方案，也可参考 [pow-amapx](https://ext.dcloud.net.cn/plugin?id=26117)

### 高德定位、地图、导航全功能插件，功能持续增加中
* 支持驾车导航，步行导航，骑行导航
* 支持一键导航（API 式调用）
* 支持导航作为页面组件（自己决定导航组件在页面上展示的尺寸）
* 支持类似微信的在地图上选择位置的功能（在示例项目中`chooseLocation.nvue`）
* 支持地图展示折现/标记点及气泡，多个标记点可以同时展示气泡
* 支持地图截图功能
* 支持热力图功能
* 支持单次定位和持续定位功能
* 支持定位权限请求
* 支持逆地理信息搜索、附近的 POI 搜索，根据关键字进行 POI 搜索功能
* 支持轨迹纠偏，可传入原始轨迹点并分段回调纠偏结果
* 支持tts功能（安卓端使用高德导航组件，ios端使用系统自带）
* 关于【后台】定位，开始持续定位时，会去申请后台定位权限，申请成功后，即使app退到后台，定位也会继续。如果用户没同意后台定位权限。那就得自己做界面提示用户，让用户去设置界面手动去设置允许后台(始终)定位权限了

### 使用步骤
1. 申请高德key
2. 导入本插件
3. 【安卓】如果是`uniapp`项目，在`manifest.json`中配置`targetSdkVersion`的值为`33`或以上，插件可以申请通知栏权限，否则要开发者自己实现通知栏权限申请
4. 【使用本页示例项目打 iOS 自定义基座前】请先把示例工程 `manifest.json` 里的 `name` 字段改成 **10 个字以内**（过长可能导致 iOS 自定义基座打包失败），再打基座
5. 打自定义基座
6. 高德key通过`setAmapKey`方法传入插件，并且调用隐私协议方法`amapPrivacyDidShow`和`amapUserDidAgreePrivacy`。鸿蒙端需要传入第三个参数 Harmony 专属 Key：`setAmapKey(iosKey, androidKey, harmonyKey)`。
7. 调用定位、导航、地图、TTS相关方法

### 高德key设置步骤
1. 先在hbuilderx打自定义基座的那个界面确定好`包名`和`sha1`（先不打包）
2. 用步骤1得到的`包名`和`sha1`去申请`高德key`
3. 把插件的`setAmapKey`接口里面传入的key，改成步骤2申请到的`高德key`
4. 打自定义基座或生产包

### 世界地图（国际图）
如果需要展示国外地图，可以调用 `loadWorldVectorMap` 接口加载世界地图。需要在地图初始化之前调用。
```javascript
import { loadWorldVectorMap } from '@/uni_modules/pow-amapall'

// 在应用启动时调用，需要在地图展示之前调用
loadWorldVectorMap(true)  // 加载世界地图
// loadWorldVectorMap(false) // 不加载世界地图（默认）
```

### 安卓签名设置方法（任选一种）
1. 方法一，用uniapp的云端测试证书，然后在uniapp的app管理页面能找到sha1
2. 方法二，用自有证书，建议去[香蕉云编](https://www.yunedit.com/createcert)搞一个，免费还能永久保存，很方便


### 项目支持
* 支持`uniapp` 项目和 `uniappx` 项目
* 本页示例项目是 `uniapp` 示例项目
* 使用本页示例项目打 **iOS 自定义基座**前，请将 `manifest.json` 的 `name` 改为 **10 个字以内**后再打包
* `uniappx` 示例项目地址： [https://gitcode.com/qqbuy/pow-amapall-uniappx](https://gitcode.com/qqbuy/pow-amapall-uniappx)

### 导航回调信息
* 导航过程中有信息回调
回调内容参考 [pow-uts导航回调信息](https://kdocs.cn/l/cag8St6Z4cwV)

### 组件导航自定义语音播报
* `pow-amap-navi` 组件新增 `useGaodeTts` 属性，默认 `true`
* 设置 `:useGaodeTts="false"` 后，可通过 `@naviCallback` 接收 `event === 'naviText'` 的播报文字，自行对接业务 TTS

```vue
<pow-amap-navi
  ref="naviRef"
  :isTravelMode="false"
  :useGaodeTts="false"
  @naviCallback="onNaviCallback"
></pow-amap-navi>
```

```js
onNaviCallback(args) {
  let detailStr = args.detail
  if (typeof detailStr === 'object' && detailStr.detail) {
    detailStr = detailStr.detail
  }
  const detail = typeof detailStr === 'string' ? JSON.parse(detailStr) : detailStr
  if (detail && detail.event === 'naviText' && detail.text) {
    console.log('收到导航播报文案:', detail.text)
    // 在这里调用你自己的 TTS
  }
}
```

### 货车算路触发条件

高德导航 SDK 的货车和驾车共用 `calculateDriveRoute`。SDK 不根据 `naviType` 或 `calculateTruckRoute` 方法名判断货车模式，而是根据**算路前设置的车辆信息**判断：

* Android 的 `AMapCarInfo.carType`、iOS 的 `AMapNaviVehicleInfo.type` 为 `1`、`3` 或 `5` 时走货车算路
* 未传 `carInfo` 或 `carInfo.type=0` 时走普通驾车算路
* 车辆信息必须在调用算路接口前设置，否则本次算路不生效
* 货车路径规划是高德收费能力，需要先向高德申请试用或正式开通；未开通时即使参数正确也会算路失败

组件导航示例参数：

```js
const params = {
  naviType: 'truck',
  carInfo: {
    plateNumber: '京C123456',
    type: '1',       // 1/3/5 为货车，0 为小车
    size: '4',       // 重型货车
    width: '2.5',
    height: '3.56',
    length: '7.3',
    load: '25.99',
    weight: '20',
    axis: '6',
    restriction: true,
    loadSwitch: true
  }
}

this.$refs.naviRef.calculateTruckRoute(JSON.stringify(params))
```

`navi-param.nvue` 和 `navi-view.nvue` 包含完整的货车算路示例。插件会在普通驾车算路前恢复 `type=0`，避免高德单例导航对象沿用上一次货车配置。

### 轨迹纠偏
调用 `processAmapTrace(tracePoints, coordType, callback)` 可对轨迹点进行纠偏。

`tracePoints` 每个点至少需要这些字段：
* `lat` 纬度
* `lon` 经度
* `loctime` 或 `time` 时间戳，单位毫秒
* `speed` 速度，单位 km/h
* `bearing` 或 `angle` 方向角，单位度

`coordType` 支持：
* `amap`
* `gps`
* `baidu`

`callback` 会返回三类结果：
* `type=processing` 分段纠偏结果
* `type=finish` 最终纠偏结果，包含 `distance`
* `type=fail` 纠偏失败信息

### 示例页面一：定位、导航、TTS功能、POI 搜索功能等所有功能入口
```
<template>
	<view class="container">
		<view class="title">定位权限</view>
		<button size="mini" class="btn" @click="jianchadingweiquanxian">申请定位权限</button>
		<button size="mini" class="btn" @click="checkIgnoreBatteryOptimization">[安卓]检查是否已开启【忽略电池优化】</button>
		<button size="mini" class="btn" @click="requestIgnoreBatteryOptimization">[安卓]向系统申请忽略电池优化</button>
		<view class="title">定位功能</view>
		<button size="mini" class="btn" @click="getOnceLocation">高德单次定位</button>
		<button size="mini" class="btn" @click="startLocation">开始持续后台定位</button>
		<button size="mini" class="btn" @click="stopLocation">结束持续后台定位</button>
		<view class="title">地图功能</view>
		<button size="mini" class="btn" @click="gotoMapView">进入地图页面</button>
		<button size="mini" class="btn" @click="gotoRouteDemo">路线规划Demo</button>
		<button size="mini" class="btn" @click="gotoChooseLocation">选择地址</button>
		<button size="mini" class="btn" @click="gotoMapDialog">弹窗地图页面</button>
		<view class='title'>离线地图-无需自己开发页面</view>
		<button size="mini" class="btn" @click="gotoOffline">进入高德自带离线地图页面</button>
		<view class='title'>离线地图-接口-用于自己后台管理</view>
		<button size="mini" class="btn" @click="kexiazaiCities">获取支持离线地图的城市列表</button>
		<button size="mini" class="btn" @click="xiazaiCity">下载某个城市</button>
		<button size="mini" class="btn" @click="xiazaijinduCity">检查城市下载进度</button>
		<button size="mini" class="btn" @click="xinbanbenCity">检查城市是否有新版本离线包</button>
		<button size="mini" class="btn" @click="shanchuCity">删除某个已下载的城市</button>
		<view class="title">导航功能</view>
		<button size="mini" class="btn" @click="daohang">开始高德导航(API方式一键导航)</button>
		<button size="mini" class="btn" @click="gotoNavi">进入导航组件页面</button>
		<view class="title">TTS功能</view>
		<input class="voice-input" placeholder="播放文字" :value="ttsText" @input="inputTTSText" />
		<button size="mini" class="btn" @click="readTTS">播放上面的文字</button>
		<view class="title">搜索功能</view>
		<button size="mini" class="btn" @click="searchRegeocode">搜索逆地理信息</button>
		<button size="mini" class="btn" @click="searchGeocode">搜索地理信息</button>
		<button size="mini" class="btn" @click="searchPoiNearby">搜索附近的poi</button>
		<button size="mini" class="btn" @click="searchPoiWithKeyword">根据关键字搜索poi</button>
		<view class="title">其他功能</view>
		<button size="mini" class="btn" @click="zuobiaozhuanhuan">坐标转换</button>
		<button size="mini" class="btn" @click="zhixianjuli">直线距离</button>
		<button size="mini" class="btn" @click="mianji">面积计算</button>
		<button size="mini" class="btn" @click="jiashilicheng">计算行驶里程</button>
		<button size="mini" class="btn" @click="fanyi">翻译</button>
		<button size="mini" class="btn" @click="toggleWorldMap">{{worldMapEnabled ? '关闭' : '开启'}}世界地图</button>
	</view>
</template>

<script>
	import {
		amapPrivacyDidShow,
		amapUserDidAgreePrivacy,
		setAmapKey,
		loadWorldVectorMap,
		getAmapLocation,
		startAmapLocation,
		stopAmapLocation,
		startAmapNavi,
		amapTTS,
		speakRu,
		manageOfflineMap,
		checkAndRequestLocationPermission,
		checkIgnoreBatteryOptimization,
		requestIgnoreBatteryOptimization,
		searchAmapRegeocode,
		searchAmapGeocode,
		searchAmapPoisNearby,
		searchAmapPoisWithKeywords,
		addMarkerToAmapNavi, //注意：必须在导航页面弹出来之后调用才能生效。
		removeMarkerFromAmapNavi,
		removeAllMarkersFromAmapNavi,
		offlineMapCities,
		offlineMapDownloadCity,
		offlineMapCityDownloadPercent,
		offlineMapCityHasNewVersion,
		offlineMapDeleteCity,
		amapCoordFromOtherCoord,
		amapLineDistance,
		amapCaculateArea,
		searchAmapDrivingDistance
	} from '@/uni_modules/pow-amapall'
	import FanyiClient from './fanyi'
	export default {
		data() {
			return {
				ttsText: '我是文字转语音,支持英语,hello',
				useGaodeTtsWhenNavi: true,
				worldMapEnabled: false
			}
		},
		onReady() {
			uni.setNavigationBarTitle({
				title: '高德demo'
			})

			amapPrivacyDidShow() 		// 必须在 setAmapKey 之前调用,不然地图出不来
			amapUserDidAgreePrivacy() 	// 必须在 setAmapKey 之前调用,不然地图出不来
			setAmapKey(
				'2d3da96f1736d9403288c6ed95a5e85f',
				'72566fdc715020e355f355e4d9b7ceb1',
				'dc45c88c0fb6dbd5ffb54cd33475ab48'
			) // 参数依次是 ios key、Android key、Harmony key

		},
		methods: {
			gotoMapDialog() {
				uni.navigateTo({
					url: './mapDialog'
				})
			},
			toggleWorldMap() {
				this.worldMapEnabled = !this.worldMapEnabled
				loadWorldVectorMap(this.worldMapEnabled)
				uni.showToast({
					title: `世界地图已${this.worldMapEnabled ? '开启' : '关闭'}，重新进入地图页面生效`,
					icon: 'none',
					duration: 2000
				})
			},
			async fanyi() {
				let chineseTxt = '前方 100 米右转'
				try {
					let targetLang = 'en'
					// targetLang = 'ru'
					const result = await FanyiClient.fanyi(chineseTxt,  targetLang)
					if (result) {
						uni.showToast({
							title: `翻译结果: ${result}`,
							icon: 'none',
							duration: 3000
						})
						console.log('翻译成功:', result)
						speakRu(result, targetLang, 0.6) //播报的文字；播报的语种目前支持英语和俄语； 播报的语速
					} else {
						uni.showToast({
							title: '翻译失败',
							icon: 'error'
						})
					}
				} catch (error) {
					console.error('翻译错误:', error)
					uni.showToast({
						title: '翻译出错',
						icon: 'error'
					})
				}
			},
			mianji() {
				// 计算两个坐标之间的面积（平方米) 。测试数据在浦东那块
				let leftTopLat = 31.104115
				let leftTopLng = 121.674056
				let rightBottomLat = 30.928982
				let rightBottomLng = 121.88154
				let distance = amapCaculateArea(leftTopLat, leftTopLng, rightBottomLat, rightBottomLng)
				uni.showToast({
					title: `面积计算:${distance.toFixed(2)}平方米`,
					icon: 'none',
				})
			},
			zhixianjuli() {
				// 计算两个坐标之间的直线距离
				let lat1 = 29.579084
				let lon1 = 114.230751
				let lat2 = 30.579084
				let lon2 = 115.230751
				let distance = amapLineDistance(lat1, lon1, lat2, lon2)
				uni.showToast({
					title: `直线距离:${distance.toFixed(2)}米`,
					icon: 'none',
				})
			},
			jiashilicheng() {
				// 计算行驶里程（驾车距离）
				uni.showLoading({ title: '计算中...' })
				// 多个起点
				let origins = [
					{ lat: 39.90403, lon: 116.407525 },
					{ lat: 39.90000, lon: 116.407525 },
					{ lat: 38.540103, lon: 116.978787 }
				]
				// 终点
				let destLat = 39.90455
				let destLon = 116.407555
				// type: 0-直线距离, 1-驾车距离
				searchAmapDrivingDistance(origins, destLat, destLon, 1, res => {
					uni.hideLoading()
					console.log('行驶里程计算结果:', JSON.stringify(res))
					if (res.errCode == 0 && res.results && res.results.length > 0) {
						let firstResult = res.results[0]
						let distanceKm = (firstResult.distance / 1000).toFixed(2)
						let durationMin = (firstResult.duration / 60).toFixed(0)
						uni.showToast({
							title: `行驶距离:${distanceKm}公里，预计${durationMin}分钟`,
							icon: 'none',
							duration: 3000
						})
					} else {
						uni.showToast({
							title: `计算失败:${res.msg || '未知错误'}`,
							icon: 'none'
						})
					}
				})
			},
			zuobiaozhuanhuan() {
				//把其他坐标系的坐标,转成高德坐标
				let from = 'baidu' // baidu、gps、mapbar、aliyun、google、sosomap、mapabc 只支持小写
				let lat = 29.579084
				let lon = 114.230751
				let amapCoord = amapCoordFromOtherCoord(from, lat, lon)
				uni.showToast({
					title: `高德坐标:${JSON.stringify(amapCoord)}`,
					icon: 'none',
				})

			},
			shanchuCity() {
				//把offlineMapCities获取到的城市的name传入
				// 不加回调，ios高德没给回调
				offlineMapDeleteCity('合肥市')
			},
			xinbanbenCity() {
				offlineMapCityHasNewVersion('合肥市', res => {
					uni.showToast({
						title: `是否有新版本:${JSON.stringify(res)}`,
						icon: 'none',
						duration: 1000,
						mask: true,
					})
				})
			},
			xiazaiCity() {

				//把offlineMapCities获取到的城市的name传入，如果本地已经有了该城市，就不会再次下载
				offlineMapDownloadCity('全国概要图')
				// offlineMapDownloadCity('合肥市')
			},
			xiazaijinduCity() {
				// 0-100，0表示未开始下载，100表示下载完成，-1表示没有这个城市
				// 这个接口ios暂时不可用
				offlineMapCityDownloadPercent('合肥市', res => {
					let percent = res['percent']
					uni.showToast({
						title: `下载进度:${percent}`,
						icon: 'none',
						duration: 1000,
						mask: true,
					})

				})
			},
			kexiazaiCities() {
				offlineMapCities(res => {
					let citiesArray = res['list']
					let toastTitle = '支持下载的城市个数:' + citiesArray.length
					uni.showToast({
						title: toastTitle,
						icon: 'none'
					})
					if (citiesArray.length == 0) return
					let firstCity = citiesArray[0]
					console.log(`某个城市：${JSON.stringify(firstCity)}`);
				})
			},
			searchGeocode() {
				uni.showLoading()
				/*
				locationName - 查询地址。
				city - 可选值：cityname（中文或中文全拼）、citycode、adcode。如传入null或空字符串则为“全国”，
				*/
				searchAmapGeocode(
					'新街口',
					'320100',
					res => {
						uni.hideLoading()
						console.log('地理信息:', JSON.stringify(res))
						uni.showToast({
							title: `地理信息:${res.addressList.length}个`,
							icon: 'none',
						})
					}
				)
			},
			searchRegeocode() {
				uni.showLoading()
				searchAmapRegeocodeWithRadius(
					31.96875, //纬度
					118.798039, //经度
					1000, //搜索半径，单位米，范围 1-3000
					res => {
						uni.hideLoading()
						console.log('逆地理信息:', JSON.stringify(res))
						uni.showToast({
							title: `逆地理信息:${JSON.stringify(res)}`,
							icon: 'none',
						})
					})
			},
			searchPoiNearby() {
				uni.showLoading()
				// 第 5 个参数 options 可选；默认不启用高阶库，兼容老调用。
				// 若已开通高阶库权限（Android PremiumType.ENTIRETY / iOS AMapPOISearchTypeEntirety / 鸿蒙 PremiumType.ENTIRETY），可取消下面注释并传入 usePremium: true。
				// searchAmapPoisNearby(31.96875, 118.798039, 1000, res => { ... }, { usePremium: true })
				searchAmapPoisNearby(
					31.96875, //纬度
					118.798039, //经度
					1000, //搜索半径
					res => {
						uni.hideLoading()
						console.log('附近的poi:', JSON.stringify(res))
						uni.showToast({
							title: `附近的poi:${res.pois.length}个`,
							icon: 'none',
						})
					}
					// , {
					// 	// 高阶库能力（需对应 key/商务配置）；默认不传，保持普通库搜索
					// 	usePremium: true
					// }
				)
			},
			searchPoiWithKeyword() {
				uni.showLoading()
				// 第 4 个参数 options 可选；要返回子 POI，必须显式传 includeSubPois: true。
				// 高阶库：可在 options 中加 usePremium: true（需对应 key/商务配置）；默认不启用。
				// searchAmapPoisWithKeywordsSortNearby 同样支持 options.usePremium。
				searchAmapPoisWithKeywords(
					'餐厅', //关键字
					'南京', //城市
					res => {
						uni.hideLoading()
						console.log('关键字搜索poi:', JSON.stringify(res))
						uni.showToast({
							title: `关键字搜索poi:${res.pois.length}个`,
							icon: 'none',
						})
					},
					{
						// 关键字搜索默认不返回子 POI；这里显式开启
						includeSubPois: true
						// , usePremium: true // 高阶库能力，默认不启用
					})
			},
			jianchadingweiquanxian() {
				checkAndRequestLocationPermission((res) => {
					console.log(`请求权限结果:${JSON.stringify(res)}`)
					uni.showToast({
						title: `请求权限结果:${res.msg}`,
						icon: 'none'
					})
				})
			},
			checkIgnoreBatteryOptimization() {
				checkIgnoreBatteryOptimization((res) => {
					console.log(`检查忽略电池优化结果:${JSON.stringify(res)}`)
					uni.showToast({
						title: res.msg || '检查完成',
						icon: 'none'
					})
				})
			},
			requestIgnoreBatteryOptimization() {
				requestIgnoreBatteryOptimization((res) => {
					console.log(`申请忽略电池优化结果:${JSON.stringify(res)}`)
					uni.showToast({
						title: res.msg || '已发起申请',
						icon: 'none'
					})
				})
			},
			gotoOffline() {
				manageOfflineMap()
			},
			gotoMapView() {
				uni.navigateTo({
					url: './mapview'
				})
			},
			gotoRouteDemo() {
				uni.navigateTo({
					url: './routeDemo'
				})
			},
			gotoNavi() {
				uni.navigateTo({
					url: './navi-param'
				})
			},
			gotoChooseLocation() {
				uni.navigateTo({
					url: './chooseLocation',
					events: {
						chooseLocation: (res) => {
							console.log('用户选择的地址:', JSON.stringify(res))
						}
					}
				})
			},
			inputTTSText(e) {
				console.log('输入了文字：', e.detail.value)
				this.ttsText = e.detail.value
			},
			readTTS() {
				if (this.ttsText == '') {
					uni.showToast({
						title: '输入播放文字',
						icon: 'error'
					})
					return
				}
				amapTTS(this.ttsText)
			},
			getOnceLocation() {
				uni.showLoading({
					title: '获取定位',
					mask: true
				})
				// uni.getLocation({
				// 	success(res) {
				// 		console.log(`uni res:${JSON.stringify(res)}`);
				// 	},
				// 	complete() {
				// 		uni.hideLoading()
				// 	}
				// })
				getAmapLocation({
				    needAddress: true, //是否需要返回位置描述文字信息，此功能需要iOS和安卓的key在高德后台正确配置
				    accuracy: 200 //期望的定位误差，单位：米，一般填 5 、100、200 ，误差越大，定位速度越快，在安卓端：<=10 会传 Hight_Accuracy 给高德，10到 100传 Device_Sensors，100以上传 Battery_Saving
				}, res => {
				    let log = `单次定位回调 ${JSON.stringify(res)}`
				    console.log(log)
				    uni.hideLoading()
				    uni.showToast({
				        title: log,
				        icon: 'none'
				    })
				})
			},
			startLocation() {
				startAmapLocation({
					need_bg: true, //默认需要后台定位，插件内会实现高德的推荐方案，出现通知栏展示持续定位中。参考： https://lbs.Amap.com/faq/api?title=android-locsdk/guide/addition-func/android8-notice。如果不需要，传入false即可
					needAddress: true, //是否需要返回位置描述文字信息，此功能需要iOS和安卓的key在高德后台正确配置
					accuracy: 200, //期望的定位误差，单位：米，语义与单次定位一致；误差越大越省电、返回越快
					bg_title: '正在后台定位', //安卓机器后台定位时通知栏展示的文字,
					interval: 2000 //定位周期，单位毫秒，不传的话默认2000ms
				}, (res) => {
					// res是回调结果，拿到之后可以自己处理
					let log = `定位回调 ${JSON.stringify(res)}`
					console.log(log)
					uni.showToast({
						title: log,
						icon: 'none'
					})
				})
			},
			stopLocation() {
				stopAmapLocation()
			},
			daohang() {
				let naviTypeOptions = [{
					title: '驾车',
					type: 'drive'
				}, {
					title: '骑行',
					type: 'ride'
				}, {
					title: '步行',
					type: 'walk'
				}]
				uni.showActionSheet({
					title: '骑行方式',
					itemList: naviTypeOptions.map(item => `${item.title}`),
					success: (res) => {
						let naviType = naviTypeOptions[res.tapIndex].type
						startAmapNavi({
							// --------------------必传参数----------------------
							end: {
								lon: 118.798039,
								lat: 31.96875,
								name: '南京南站',
								poiId: 'B00190YPLY' //name和poiId可以不设置
							},

							// --------------------可选参数----------------------
							startNaviDirectly: false, //是否跳过路径规划页面，默认为false
							naviType: naviType, //默认为'drive'
							start: {
								lon: 118.779613,
								lat: 32.055085,
								name: '南京大学鼓楼校区',
								poiId: 'B00190B4AC'
							},

							//只有驾车导航支持途径点，骑行和步行不支持途径点
							via: [{
								poiId: "B001905HYA",
								name: "南京站",
								lon: 118.797499,
								lat: 32.087104
							}],

							//货车导航设置车辆参数即可
							// carInfo:{
							//     plateNumber:'京N66Y66',//车牌号
							//     type:'1',//0:燃油客车; 1:燃油货车; 2:纯电动客车; 3:纯电动货车; 4:插电式混动客车; 5:插电式混动货车; 11:摩托车. 默认0(小车). 注意:只有设置了货车, 其他关于货车的属性设置才会生效
							//     size:'4',//设置货车的大小，1-微型货车 2-轻型/小型货车 3-中型货车 4-重型货车，默认为2
							//     width:'2.5' ,//设置货车的最大宽度，单位：米，mCarType = 1时候生效，取值[0-25.5]，默认2.5米
							//     height:'3.5',//设置货车的高度，单位：米，mCarType = 1时候生效，取值[0-25.5],默认1.6米
							//     length:'7.3',//设置货车的最大长度，单位：米，mCarType = 1时候生效，取值[0-25]，默认6米
							//     load:'0',//设置货车的总重，即车重+核定载重，单位：吨，mCarType = 1时候生效，取值[0-6553.5]
							//     weight:'2.5',//设置货车的核定载重，单位：吨，mCarType = 1时候生效，取值[0-6553.5]
							//     axies:'2',//设置货车的轴数，mCarType = 1时候生效，取值[0-255]，默认为2
							//     restriction: true ,//设置是否躲避车辆限行，true代表躲避车辆限行，false代表不躲避车辆限行,默认为true
							//     loadSwitch: true //设置货车重量是否参与算路，true-重量会参与算路；false-重量不会参与算路。默认为false
							// }
							useGaodeTts: this.useGaodeTtsWhenNavi ,// 是否使用高德内置导航，只对驾车导航有效，默认是 true
							broadcastType: 2, // 0-详细(默认)，1-简洁，2-静音
						}, async (res) => {
							// res是回调结果，拿到之后可以自己处理
							let log = `导航回调 ${JSON.stringify(res)}`
							console.log(log)
							if(this.useGaodeTtsWhenNavi == true){
								return
							}
							
							// 下面这段是定制需求,导航播报英语或者俄语，正常情况不需要
							// let type = res['type']
							// if (type == 'naviText') {
							// 	let info = res['info']
							// 	let text = info['text']
							// 	console.log(`收到播报文字：${text},  开始翻译`)
							// 	let textChinese = text.trim()
							// 	if (textChinese.length == 0) {
							// 		console.log(`导航给的播报文字为空，不播报`)
							// 		return
							// 	}
							// 	let target = 'en' // 换成 'ru' 就是翻译成俄语播报
							// 	target = 'ru'
							// 	const result = await FanyiClient.fanyi(text,  target)
							// 	console.log(`vue收到翻译结果:${result}`);
							// 	speakRu(result, target, 0.6) // 播报文字；播报语种；播报语速
							// }
						})

						//演示在导航底图上添加 marker 的功能（该方法可用,只是demo中暂时注释掉了)
						//                  setTimeout(() => {
						//                      let markers = [{
						//                          id: 'uuid111', //marker的唯一id，不能重复
						//                          lat: 32.07634127,
						//                          lng: 118.77755662,
						//                          title: '天安门',
						//                          icon: 'https://s11.ax1x.com/2023/03/17/ppGtKhD.png', //目前只支持网络图片，免费生成网络图片的地址 imgse.com
						//                          iconWidth: 60,
						//                          iconHeight: 60, //单位 px , iconWidth和iconHeight成对传，否则不生效
						//                          zIndex: 1
						//                      }]
						// console.log('添加 marker')
						//                      addMarkerToAmapNavi(JSON.stringify(markers))
						//                  }, 3000)

						// 演示在导航底图上添加 marker 的功能（该方法可用,只是demo中暂时注释掉了)
						// setTimeout(()=>{
						//     let markerIds = ['uuid111']
						//     removeMarkerFromAmapNavi(JSON.stringify(markerIds))
						//     // removeAllMarkersFromAmapNavi()
						// }, 10000)
					}
				})


			}

		}
	}
</script>

<style>
	page {
		width: 100%;
		height: 100%;
		background-color: white;
	}

	.container {
		width: 100%;
		background-color: white;
		padding-bottom: 20rpx;
	}

	.btn {
		margin: 4px 6px 0 6px;
		font-size: 12px;
	}

	.voice-input {
		border-radius: 4px;
		border: 1px solid #ccc;
		margin-top: 10px;
		margin-left: 10px;
		margin-right: 10px;
		padding: 5px;
	}

	.title {
		margin-top: 12px;
		margin-left: 8px;
		font-size: 16px;
		font-weight: bold;
	}
</style>
```

### 示例页面二：地图功能

```
<template>
	<view class="container">
		<view class="map-container">
			<pow-amapall class="map" ref='amap' :initlocation='myinitlocation' @markerClick='markerBeiDianJiLe' @regionDidChange='shijiaoJieshuBianhua'
				@regionWillChange='shijiaoKaishiBianhua' @mapClick='mapBeiDianJiLe' @markerDrag='markerBeiTuodong' @mapScreenshotRes='ditujietuhuidiao'
				@screenPointByLngLatRes='pingmuzuobiaojieguo' @latLngByscreenPointRes='jingweiduzuobiaojieguo'></pow-amapall>
		</view>
		<view class="options">
			<button type="primary" class="controlbtn" size="mini" @click="jianchadingweiquanxian">检查定位权限</button>
			<button type="primary" class="controlbtn" size="mini"
				@click="showzijiweizhi">{{didShowMyLocation?'隐藏':'展示'}}自己位置</button>
			<button type="primary" class="controlbtn" size="mini" @click="qiehuantuceng">切换图层</button>
			<button type="primary" class="controlbtn" size="mini"
				@click="showlukuangxinxi">{{didShowTraffic?'隐藏':'展示'}}路况信息</button>
			<button type="primary" class="controlbtn" size="mini"
				@click="showguiweianniu">{{didShowMyLocationBtn?'隐藏':'展示'}}归位按钮</button>
			<button type="primary" class="controlbtn" size="mini"
				@click="showbilichi">{{didShowScaleSize?'隐藏':'展示'}}比例尺可见</button>
			<button type="primary" class="controlbtn" size="mini"
				@click="showsuofanganniu">{{didShowZoomBtn?'隐藏':'展示'}}缩放按钮</button>
			<button type="primary" class="controlbtn" size="mini"
				@click="showzhinanzhenanniu">{{didShowCompassBtn?'隐藏':'展示'}}指南针按钮</button>
			<button type="primary" class="controlbtn" size="mini"
				@click="enablesuofangshoushi">{{enableZoomGesture?'禁止':'允许'}}缩放手势</button>
			<!-- 拖拽，倾斜，旋转手势控制 -->
			<button type="primary" class="controlbtn" size="mini"
				@click="enabletuozhuaishoushi">{{enableScrollGesture?'禁止':'允许'}}拖拽手势</button>
			<button type="primary" class="controlbtn" size="mini"
				@click="enableqingxieshoushi">{{enableTiltGesture?'禁止':'允许'}}倾斜手势</button>
			<button type="primary" class="controlbtn" size="mini"
				@click="enablexuanzhuanshoushi">{{enableRotateGesture?'禁止':'允许'}}旋转手势</button>
			<button type="primary" class="controlbtn" size="mini"
				@click="zhongyingwen">切换到{{switchToLanguage}}文地图</button>
			<button type="primary" class="controlbtn" size="mini" @click="movedituzhongxindian">移动地图中心点</button>
			<button type="primary" class="controlbtn" size="mini" @click="suofangditu">缩放地图</button>
			<button type="primary" class="controlbtn" size="mini" @click="shezhisuofangfanwei">设置缩放范围</button>
			<button type="primary" class="controlbtn" size="mini" @click="tianjiamarker">添加marker</button>
			<button type="primary" class="controlbtn" size="mini" @click="shanchumarker">删除指定marker</button>
			<button type="primary" class="controlbtn" size="mini" @click="shanchusuoyoumarker">删除所有marker</button>
			<button type="primary" class="controlbtn" size="mini" @click="huazhexian">画折线</button>
			<button type="primary" class="controlbtn" size="mini" @click="huacaihongxian">绘制彩虹线</button>
			<button type="primary" class="controlbtn" size="mini" @click="shanchuzhexian">删除某条折线</button>
			<button type="primary" class="controlbtn" size="mini" @click="shanchusuoyouzhexian">删除所有折线</button>
			<button type="primary" class="controlbtn" size="mini" @click="huayuanxing">画圆形</button>
			<button type="primary" class="controlbtn" size="mini" @click="shanchuyuanxing">删除某个圆形</button>
			<button type="primary" class="controlbtn" size="mini" @click="shanchusuoyouyuanxing">删除所有圆形</button>
			<button type="primary" class="controlbtn" size="mini" @click="huaduobianxing">画多边形</button>
			<button type="primary" class="controlbtn" size="mini" @click="shanchuduobianxing">删除某个多边形</button>
			<button type="primary" class="controlbtn" size="mini" @click="shanchusuoyouduobianxing">删除所有多边形</button>
			<button type="primary" class="controlbtn" size="mini" @click="suofangbaohanmarkers">缩放以包含marker</button>
			<button type="primary" class="controlbtn" size="mini" @click="pinghuayidong">点平滑移动</button>
			<button type="primary" class="controlbtn" size="mini" @click="ditujietu">地图截图</button>
			<button type="primary" class="controlbtn" size="mini" @click="zijitubiao">改变自己位置图标</button>
			<button type="primary" class="controlbtn" size="mini" @click="zijitubiaoDefault">恢复自己位置图标</button>
			<button type="primary" class="controlbtn" size="mini"
				@click="relitu">{{didShowHeatMap?'隐藏':'展示'}}热力图</button>
			<button type="primary" class="controlbtn" size="mini" @click="hengxiangqipao">添加横向气泡</button>
			<button type="primary" class="controlbtn" size="mini" @click="huoqupingmuzuobiao">获取屏幕坐标</button>
			<button type="primary" class="controlbtn" size="mini" @click="huoqujingweiduzuobiao">获取经纬度坐标</button>
			<button type="primary" class="controlbtn" size="mini" @click="yincanglogo">隐藏logo</button>
			<button type="primary" class="controlbtn" size="mini" @click="qingxie">调整相机倾斜</button>
			<button type="primary" class="controlbtn" size="mini" @click="jump2map2"> 跳转到map2</button>
			<button type="primary" class="controlbtn" size="mini" @click="tianjiawapian">瓦片</button>
			<button type="primary" class="controlbtn" size="mini" @click="yichuwapian">移除瓦片</button>
		</view>

	</view>
</template>

<script>
	import {
		checkAndRequestLocationPermission
	} from '@/uni_modules/pow-amapall'
	import iconData from '../../assets/iconbase64.json'
	import lineTextureData from '../../assets/linetexture.json'
	
	// const iconData = require('')
	



	export default {
		onReady() {},
		onUnload() {
			console.log(`地图页面nvue释放`);
		},
		data() {
			return {
				myinitlocation:'116.40964,39.904979,11', //初始化位置，经度，纬度，缩放级别
				didShowMyLocation: false,
				didShowTraffic: false,
				didShowMyLocationBtn: false,
				didShowZoomBtn: true,
				didShowCompassBtn: false,
				enableZoomGesture: true,
				enableScrollGesture: true,
				enableTiltGesture: true,
				enableRotateGesture: true,
				didShowScaleSize: true,
				didShowHeatMap: false,
				switchToLanguage: '英',
				_markers: [{
						id: 'uuid111', //marker的唯一id，不能重复
						lat: 39.909187,
						lng: 116.397455,
						title: '天安门',
						subtitle: '天安门城楼',
						icon: 'https://s11.ax1x.com/2023/03/17/ppGtKhD.png', //目前只支持网络图片，免费生成网络图片的地址 imgse.com
						iconWidth: 30,
						iconHeight: 30, //单位 px , iconWidth和iconHeight成对传，否则不生效
						anchor: 'center', // center 图片中间对准经纬度(常用于表示车辆行驶在路上)，bottomCenter 图片底部中间对准经纬度(常用于扎针标记位置)，默认值center
						// 如果存在callout气泡,anchor会被强制设置为bottomCenter
						callout: {
							content: '自定义的气泡1',
							textColor: '#ff88ff',
							fontSize: 13,
							textAlign: 'center',
							borderRadius: 10,
							borderColor: '#ff0000',
							borderWidth: 1,
							bgColor: '#ffffff',
							padding: 5 //气泡文字跟边框的距离
						},
						draggable: true
					},
					{
						id: 'uuid222', //marker的唯一id，不能重复
						title: '王府井',
						lat: 39.909187,
						lng: 116.412555,
						subtitle: '王府井大街',
						anchor: 'bottomCenter',
						rotate: 45, //图片旋转角度，顺时针为正，逆时针为负，单位度
						callout: {
							content: '1',
							textColor: '#ff8800',
							fontSize: 12,
							textAlign: 'center',
							borderRadius: 10,
							borderColor: '#ff0000',
							borderWidth: 3,
							bgColor: '#ffffff',
							padding: 12,
							rightIcon:{
								url: 'https://s11.ax1x.com/2023/03/17/ppGtKhD.png',
								width: 24,
								height: 24
							},
							leftIcon:{
								url: 'https://s11.ax1x.com/2023/03/17/ppGtKhD.png',
								width: 30,
								height: 30
							}
						}
					},
					{
						id: 'uuid333', //marker的唯一id，不能重复
						title: '社区',
						lat: 39.959187,
						lng: 116.397455,
						subtitle: '老舍茶馆',
						anchor: 'bottomCenter',
						iconBase64: iconData.imageBase64,
						iconWidth: 40,
						iconHeight: 40, //单位 px , iconWidth和iconHeight成对传，否则不生效
					},
					{
						id: 'uuid444', //marker的唯一id，不能重复
						title: '圆角测试',
						lat: 39.929187,
						lng: 116.407455,
						subtitle: '圆角图片marker',
						anchor: 'center',
						icon: 'https://s41.ax1x.com/2026/01/05/pZaq0a9.jpg', //测试圆角的图片
						iconWidth: 60,
						iconHeight: 60,
						iconRadius: 30, // 给 icon 设置圆角半径，设置为宽高一半则为圆形
					},
				],
				polyline : {
					id: 'polyline111', //折线的唯一id，不能重复
					points: [
						'116.362209,39.887487',
						'116.422897,39.878002',
						'116.372105,39.90651',
						'116.428945,39.89663'
					],
					width: 20,
					isDottedLine: true,
					color: '#ff0000',
				},
				polylineCustomTextrue : {
					id: 'polylineCustomTextrue111', //折线的唯一id，不能重复
					points: [
						'116.1644,39.967577',
						'116.181611,39.88077',
						'116.248137,39.812415',
						'116.144873,39.819025',
					],
					width: 20,
					texture: lineTextureData.imageBase64,	 //自定义折线纹理，一般是画路线用，纹理素材格式：纹理图片须是正方形，宽高是2的整数幂，如64*64，否则无效；若设置了纹理图片，设置线颜色、连接类型和端点类型将无效。
				},
				rainbowPolyline: {
					id: 'rainbowPolyline111',
					points: [
						'116.338955,39.91322',
						'116.356435,39.904934',
						'116.374303,39.89757',
						'116.39387,39.903192',
						'116.414523,39.911448',
						'116.425901,39.916784',
						'116.433257,39.919347',
					],
					width: 24,
					zIndex: 999,
					lineCapType: 'LineCapRound', // 可选：LineCapButt / LineCapRound / LineCapSquare / LineCapArrow
					lineJoinType: 'LineJoinRound', // 可选：LineJoinBevel / LineJoinMiter / LineJoinRound
					colorList: ['#FFFF0000', '#FFFF7F00', '#FFFFFF00', '#FF00FF00', '#FF0000FF', '#FF8B00FF'],
					useGradient: true, // 仅当传入 colorList 时生效
				},
				circle : {
					id: 'circle111', //圆形的id，不能重复
					lat: 39.909187,
					lng: 116.397455, //圆心经纬度
					radius: 1000, //单位 m
					lineWidth: 5,
					strokeColor: '#50FF0000', //支持 argb和rgb 格式
					fillColor: '#5000ffff', //支持 argb和rgb 格式
				},
				polygon: {
					id: 'polygon111', //多边形的id，不能重复
					points: [
						'116.404,39.915',
						'116.408,39.917',
						'116.412,39.919',
						'116.412,39.921',
						'116.410,39.923',
						'116.406,39.923',
						'116.404,39.921'
					],
					lineWidth: 5,
					strokeColor: '#FF0000',
					fillColor: '#80FF0000', 
				}
			}
		},
		methods: {
			markerBeiTuodong(args){
				console.log(`demo收到添加的marker被拖动：${args.detail}`)
			},
			tianjiawapian(){
				// 目前仅安卓支持
				this.$refs.amap.addTileOverlay(JSON.stringify({
					id:'tileoverlay111',
					dir: 'mapsxyz', // 瓦片放入安卓机器 /sdcard/Android/data/com.dcloud.pow/files/mapsxyz/10/888/444.png  下 ，其中 'com.dcloud.pow' 是包名， mapsxyz从参数传进去，10 是缩放等级，888 是高德需要的图片的x值，444是高德需要的图片的y值
					width: 256
				}))
			},
			yichuwapian(){
				this.$refs.amap.removeTileOverlay(JSON.stringify({
					id:'tileoverlay111'
				}))
			},
			jump2map2(){
				uni.navigateTo({
					url:'/pages/index/mapview2'
				})
			},
			qingxie(){
				let degrees = [0, 15, 25, 35, 45] //范围为[0.f, 60.f]，但高于40度的角度需要在缩放到16级以上才能生效
				uni.showActionSheet({
					title:'选择倾斜角度',
					itemList:degrees.map(item => item.toFixed(0)),
					success:(res)=>{
						let selected = degrees[res.tapIndex]
						this.$refs.amap.changeCameraDegree(JSON.stringify({
							degree:selected
						}))
					}
				})
			},
			yincanglogo(){
				this.$refs.amap.hideLogo()
			},
            jingweiduzuobiaojieguo(res){
                console.log(`获取经纬度坐标的结果：${JSON.stringify(res.detail)}`)
            },
            huoqujingweiduzuobiao() {
                let params = [{
                    x: 100,
                    y: 100,
                }]
                console.log(`获取经纬度坐标开始${JSON.stringify(params)}`)
                // 需要传入一个数组
                this.$refs.amap.getLngLatByScreenPoint(JSON.stringify(params))
            },
			pingmuzuobiaojieguo(res) {
				console.log(`获取屏幕坐标的结果：${JSON.stringify(res.detail)}`)
			},
			huoqupingmuzuobiao() {
				let params = [{
					lat: 39.909187,
					lng: 116.412555
				}]
                
                console.log(`获取屏幕坐标开始${JSON.stringify(params)}`)
                // 需要传入一个数组
				this.$refs.amap.getScreenPointByLngLat(JSON.stringify(params))
			},
			hengxiangqipao() {
				let params = [{
					id: 'horizontal-marker-1',
					lat: 39.909187,
					lng: 116.412555,
					leftTitle: '黑', //leftTitle和leftTitleBase64二选一
                    // leftTitleBase64: iconData.imageBase64,
					leftFontColor: '#ff0000',
					leftFontSize: 16, //sp
					leftBgColor: '#ffffff',
					leftBorderRadius: 45,
					leftBorderColor: '#ff0000',
					leftBorderWidth: 4,
					height: 90, //px
					rightTitle: '这里有4个符合条件',
					rightFontColor: '#dd3399',
					rightFontSize: 12, //sp
                    rightBgColor: '#999999', 
                    rightBorderRadius: 15,
                    rightBgTextPadding: 10,
					needShadow:true
				}]
				this.$refs.amap.addMarkersWithHorizontalCallout(JSON.stringify(params))
			},
			relitu() {
				if (this.didShowHeatMap) {
					this.$refs.amap.removeHeatMap(JSON.stringify({
						// id:'heatmap111'
					}))
					this.didShowHeatMap = false
				} else {
					// 生成热力图模拟数据 ，是个数组，每个元素是个对象，包含lat、lng、intensity
					let points = []
					let baseLat = 39.904979;
					let baseLng = 116.40964;
					for (let i = 0; i < 500; i++) {
						let point = {}
						point.lat = baseLat + Math.random() * 0.5 - 0.25
						point.lng = baseLng + Math.random() * 0.5 - 0.25
						point.intensity = 1 //权重
						points.push(point)
					}

					let params = {
						id:'heatmap111',
						points: points,
						gradient: {
							colors: ['#00FF00', '#FFFF00', '#FF0000'],
							startPoints: [0.2, 0.5, 0.9]
						},
					}
					this.$refs.amap.showHeatMap(JSON.stringify(params))
					this.didShowHeatMap = true
				}

			},
			zijitubiao() {
				let myLocationIconParams = {
					icon: 'https://s11.ax1x.com/2023/03/17/ppGtKhD.png',
					// iconBase64: iconData.imageBase64,
				}
				// 展示自身位置，并且设置当前位置的自定义图标，不再是个小蓝点
				// 安卓端会保持蓝点朝向旋转；iOS 端在开启 updatingMapCenter 时会使用官方朝向跟随模式
				this.$refs.amap.setMyLocationIcon(JSON.stringify(myLocationIconParams))
			},
			zijitubiaoDefault() {
				// 恢复自身位置为默认图标
				this.$refs.amap.setMyLocationIcon(JSON.stringify({}))
				console.log('恢复默认定为图标完成')
			},
			ditujietuhuidiao(res) {
				console.log(`截图回调:${JSON.stringify(res)}`);
				let resObj = JSON.parse(res.detail)
				let imagePath = `${resObj.path}`
				let toastString =
					`截图路径:${imagePath}\n截图是否完整:${resObj.hasGrid == false}`; //hasGrid 是否有网格参考 https://lbs.amap.com/api/ios-sdk/guide/interaction-with-map/map-screenshot
				uni.showModal({
					title: '提示',
					content: toastString,
					showCancel: true,
					confirmText: '查看',
					success(click) {
						if (click.confirm) {
							if (uni.getSystemInfoSync().platform == 'android') {
								uni.navigateTo({
									url: `/pages/common/imagePreview?src=file://${imagePath}`
								})
							} else {
								uni.previewImage({
									urls: [imagePath]
								})
							}
						}
					}
				})
			},
			ditujietu() {
				console.log('ditujietu');
				this.$refs.amap.mapScreenshot()
			},
			mapBeiDianJiLe(args) {
				console.log(`地图被点击了:${args.detail}`)
			},
			shijiaoKaishiBianhua(args) {
				console.log(`视角开始变化:${args.detail}`)
				let detail = JSON.parse(args.detail)
				console.log(`视角开始变化旋转角度:${detail.rotation}°`)
				console.log(`视角开始变化左上:${detail.leftTopLng},${detail.leftTopLat},右下:${detail.rightBottomLng},${detail.rightBottomLat}`)
			},
			shijiaoJieshuBianhua(args) {
				console.log(`视角结束变化:${args.detail}`)
				let detail = JSON.parse(args.detail)
				console.log(`视角结束变化旋转角度:${detail.rotation}°`)
				console.log(`视角结束变化左上:${detail.leftTopLng},${detail.leftTopLat},右下:${detail.rightBottomLng},${detail.rightBottomLat}`)

			},
			zhongyingwen() {
				let params = {
					switchToLanguage: this.switchToLanguage //入参可选：中/英
				}
				this.$refs.amap.changeLanguage(JSON.stringify(params))

				if (this.switchToLanguage == '英') {
					this.switchToLanguage = '中'
				} else {
					this.switchToLanguage = '英'
				}
			},
			pinghuayidong() {
				this.$refs.amap.zoomTo(JSON.stringify({
					zoomLevel: 13
				}))
				let testPoints = [
					'116.37,39.91',
					'116.380298, 39.907771',
					'116.38, 39.90',
					'116.385298, 39.907771',
					'116.40, 39.90',
					'116.40772, 39.909252',
					'116.41, 39.89',
					'116.423857, 39.889498',
					'116.422312, 39.899639',
					'116.425273, 39.902273'
				]
				//画一条线，方便观察移动轨迹
				let polylinexxx = {
					id: 'polylinexxx', //折线的唯一id，不能重复
					points: testPoints,
					width: 10,
					isDottedLine: false,
					color: '#ff0000',
					zIndex: 1000,
				}
				this.$refs.amap.drawPolyline(JSON.stringify(polylinexxx))

				// 开始添加一个平滑移动的marker
				let options = {
					points: testPoints,
					icon: 'https://s21.ax1x.com/2024/03/13/pFcsHVP.png', //支持网络图片、本地图片路径；也可改用 iconBase64
					duration: 10, //单位 秒
					id: 'animate111', // 用来做删除和多次平滑移动，如果要实现多次移动同一个marker，多次调用addMoveAnimation时传相同id即可
					removeMarkerWhenFinish: true, //动画结束后是否需要移除
					iconWidth: 75,
					iconHeight: 75,
					anchor: 'center', //可选项： center 图片中间对准经纬度(常用于表示车辆行驶在路上)，bottomCenter 图片底部中间对准经纬度(常用于扎针标记位置)，默认值center
					callout: {
						content: '平滑移动气泡',
						leftIcon: {
							url: 'https://s11.ax1x.com/2023/03/17/ppGtKhD.png', // 支持网络图片、本地图片路径、base64
							width: 30,
							height: 30
						},
						rightIcon: {
							url: 'https://s11.ax1x.com/2023/03/17/ppGtKhD.png', // 支持网络图片、本地图片路径、base64
							width: 24,
							height: 24
						},
						textColor: '#ffffff',
						fontSize: 14,
						borderRadius: 8,
						borderColor: '#00B578',
						borderWidth: 2,
						bgColor: '#ff0fff',
						padding: 8
					}
				}

				this.$refs.amap.addMoveAnimation(JSON.stringify(options))
			},
			qiehuantuceng() {
				const options = [{
						title: '导航',
						type: 'navi'
					},
					{
						title: '卫星',
						type: 'satellite'
					},
					{
						title: '普通(默认)',
						type: 'normal'
					},
					{
						title: '夜景',
						type: 'night'
					},
					{
						title: '导航夜景',
						type: 'navinight'
					},
					{
						title: '公交',
						type: 'bus'
					}
				]
				uni.showActionSheet({
					title: '切换图层',
					itemList: options.map(item => `${item.type}`),
					success: (res) => {
						let params = {
							mapType: options[res.tapIndex].type
						}
						this.$refs.amap.setMapType(JSON.stringify(params))
					}
				})
			},
			suofangbaohanmarkers() {
				console.log('缩放地图以包含给定的多个marker，并且设置边界空白')
				let params = {
					markers: this._markers,
					paddingTop: 50, // 单位，像素
					paddingBottom: 50,
					paddingLeft: 50,
					paddingRight: 50,
					animated: true
				}

				this.$refs.amap.setVisibleIncludeMarkers(JSON.stringify(params))
			},
			markerBeiDianJiLe(markInfo) {
				console.log(`demo收到添加的marker被点击了:${markInfo.detail}`)
			},
			huayuanxing() {
				this.$refs.amap.drawCircle(JSON.stringify(this.circle))
			},
			shanchuyuanxing() {
				this.$refs.amap.removeCircle(JSON.stringify(this.circle))
			},
			shanchusuoyouyuanxing() {
				this.$refs.amap.removeAllCircles()
			},
			huaduobianxing() {
				this.$refs.amap.drawPolygon(JSON.stringify(this.polygon))
			},
			shanchuduobianxing() {
				this.$refs.amap.removePolygon(JSON.stringify(this.polygon))
			},
			shanchusuoyouduobianxing() {
				this.$refs.amap.removeAllPolygons()
			},
			shanchusuoyouzhexian() {
				this.$refs.amap.removeAllPolylines()
			},
			shanchuzhexian() {
				this.$refs.amap.removePolyline(JSON.stringify(this.polyline))
			},
			huazhexian() {
				this.$refs.amap.drawPolyline(JSON.stringify(this.polyline))
				this.$refs.amap.drawPolyline(JSON.stringify(this.polylineCustomTextrue))
			},
			huacaihongxian() {
				this.$refs.amap.removePolyline(JSON.stringify(this.rainbowPolyline))
				this.$refs.amap.drawPolyline(JSON.stringify(this.rainbowPolyline))
			},
			shezhisuofangfanwei() {
				let zoomLevel = {
					min: 10,
					max: 15
				}
				this.$refs.amap.setMinAndZoomLevel(JSON.stringify(zoomLevel))
				uni.showToast({
					title: '设置了缩放范围是10-15',
					icon: 'none'
				})
			},
			shanchusuoyoumarker() {
				this.$refs.amap.removeAllMarkers()
			},
			shanchumarker() {
				this.$refs.amap.removeSomeMarkers(JSON.stringify(this._markers))
			},
			tianjiamarker() {
				this.$refs.amap.addMarkers(JSON.stringify(this._markers))
			},
			suofangditu() {
				let zoomOptions = [0, 5, 10, 14, 17, 21]
				uni.showActionSheet({
					title: '设置缩放级别(0到21都行)',
					itemList: zoomOptions.map(item => item + '级'),
					success: (res) => {
						let param = {
							zoomLevel: zoomOptions[res.tapIndex]
						}
						let paramString = JSON.stringify(param)
						this.$refs.amap.zoomTo(paramString)
					}
				})
			},
			movedituzhongxindian() {
				const options = [{
						title: '北京天安门',
						lat: 39.909187,
						lng: 116.397455,
					},
					{
						title: '上海迪士尼',
						lat: 31.231706,
						lng: 121.67269,
					},
					{
						title: '敦煌莫高窟',
						lat: 40.037403,
						lng: 94.805872,
					},
					{
						title: '广州塔',
						lat: 23.129163,
						lng: 113.26444,
					},
					{
						title: '布达拉宫',
						lat: 29.654471,
						lng: 91.118463,
					}

				]
				uni.showActionSheet({
					title: '选择一个中心点',
					itemList: options.map(item => `${item.title}:${item.lat},${item.lng}`),
					success: (res) => {
						let param = {
							lng: options[res.tapIndex].lng,
							lat: options[res.tapIndex].lat,
							animate: false
						}
						let paramString = JSON.stringify(param)
						this.$refs.amap.moveTo(paramString)
					}
				})
			},
			showbilichi() {
				this.$refs.amap.showScaleSize(!this.didShowScaleSize)
				this.didShowScaleSize = !this.didShowScaleSize
			},
			enabletuozhuaishoushi() {
				this.$refs.amap.enableScrollGesture(!this.enableScrollGesture)
				this.enableScrollGesture = !this.enableScrollGesture
			},
			enableqingxieshoushi() {
				this.$refs.amap.enableTiltGesture(!this.enableTiltGesture)
				this.enableTiltGesture = !this.enableTiltGesture
			},
			enablexuanzhuanshoushi() {
				this.$refs.amap.enableRotateGesture(!this.enableRotateGesture)
				this.enableRotateGesture = !this.enableRotateGesture
			},
			enablesuofangshoushi() {
				this.$refs.amap.enableZoomGesture(!this.enableZoomGesture)
				this.enableZoomGesture = !this.enableZoomGesture
			},
			showzhinanzhenanniu() {
				this.$refs.amap.showCompassBtn(!this.didShowCompassBtn)
				this.didShowCompassBtn = !this.didShowCompassBtn
			},
			showsuofanganniu() {
				this.$refs.amap.showZoomBtn(!this.didShowZoomBtn)
				this.didShowZoomBtn = !this.didShowZoomBtn
			},
			jianchadingweiquanxian() {
				checkAndRequestLocationPermission((res) => {
					console.log(`请求权限结果:${JSON.stringify(res)}`)
					uni.showToast({
						title: `请求权限结果:${res.msg}`,
						icon: 'none'
					})
				})
			},
			showzijiweizhi() {
				let params = {
					show: !this.didShowMyLocation, //是否展示自身位置
					updatingMapCenter: false //是否根据自身位置移动地图，在follow模式下，设置地图中心点、设置可见区域、滑动手势、选择marker操作都会取消follow模式
				}
				this.$refs.amap.showMyLocation(JSON.stringify(params))
				this.didShowMyLocation = !this.didShowMyLocation
			},
			showlukuangxinxi() {
				this.$refs.amap.showTraffic(!this.didShowTraffic)
				this.didShowTraffic = !this.didShowTraffic
			},
			showguiweianniu() {
				this.$refs.amap.showMyLocationBtn(!this.didShowMyLocationBtn)
				this.didShowMyLocationBtn = !this.didShowMyLocationBtn
			}


		}
	}
</script>

<style>
	.map-container {
		width: 750rpx;
		height: 550rpx;
		position: fixed;
		top: 0;
		left: 0;
	}

	.container {
		display: flex;
		flex-direction: column;
		width: 750rpx;
		position: relative;
	}

	.map {
		width: 750rpx;
		height: 550rpx;
	}

	.controlbtn {
		width: 110px;
		margin-left: 5px;
		margin-top: 3px;
	}

	.options {
		display: flex;
		flex-direction: row;
		flex-wrap: wrap;
		width: 750rpx;
		padding-top: 10rpx;
		padding-bottom: 20rpx;
		margin-top: 550rpx;
	}
</style>
```
