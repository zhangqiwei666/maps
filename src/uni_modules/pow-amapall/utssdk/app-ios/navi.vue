<template>
	<view class="defaultStyles">
	</view>
</template>
<script lang="uts">
	import { UIView } from 'UIKit'
	import { pluginLog } from '../interface.uts'

	//原生提供以下属性或方法的实现
	export default {
		/**
		 * 组件名称，也就是开发者使用的标签
		 */
		name: "pow-amap-navi",
		/**
		 * 组件涉及的事件声明，只有声明过的事件，才能被正常发送
		 */
		emits: ['naviCallback'],
		/**
		 * 属性声明，组件的使用者会传递这些属性值到组件
		 */
		props: {
			isTravelMode: {
				type: Boolean,
				default: false
			},
			useGaodeTts: {
				type: Boolean,
				default: true
			}
		},
		/**
		 * 组件内部变量声明
		 */
		data() {
			return {
				naviImpl: null as PowAmapNaviImpl | null
			}
		},

		/**
		 * 属性变化监听器实现
		 */
		watch: {
			useGaodeTts(newValue : boolean, oldValue : boolean) {
				this.naviImpl?.setUseGaodeTts(newValue)
			}
		},
		/**
		 * 规则：如果没有配置expose，则methods中的方法均对外暴露，如果配置了expose，则以expose的配置为准向外暴露
		 */
		expose: ['calculateDriveRoute', 'calculateWalkRoute', 'calculateRideRoute', 'calculateTruckRoute', 'selectRoute', 'startGPSNavi', 'startEmulatorNavi', 'stopNavi'],
		methods: {
			// 驾车路线规划
			calculateDriveRoute(params : string) {
				pluginLog('驾车路线规划:', params)
				this.naviImpl?.calculateDriveRoute(params)
			},

			// 步行路线规划
			calculateWalkRoute(params : string) {
				pluginLog('步行路线规划:', params)
				this.naviImpl?.calculateWalkRoute(params)
			},

			// 骑行路线规划
			calculateRideRoute(params : string) {
				pluginLog('骑行路线规划:', params)
				this.naviImpl?.calculateRideRoute(params)
			},

			// 货车路线规划（使用驾车导航）
			calculateTruckRoute(params : string) {
				pluginLog('货车路线规划:', params)
				this.naviImpl?.calculateTruckRoute(params)
			},

			// 选中某条路线
			selectRoute(routeId : number) {
				pluginLog('选中路线:', routeId)
				this.naviImpl?.selectRoute(routeId.toInt())
			},

			// 开始GPS导航
			startGPSNavi() {
				pluginLog('开始GPS导航')
				this.naviImpl?.startGPSNavi()
			},

			// 开始模拟导航
			startEmulatorNavi() {
				pluginLog('开始模拟导航')
				this.naviImpl?.startEmulatorNavi()
			},

			// 停止导航
			stopNavi() {
				pluginLog('停止导航')
				this.naviImpl?.stopNavi()
			},

			sendCallback(event : string, data : UTSJSONObject) {
				let result = new UTSJSONObject()
				result.set('event', event)
				result.set('detail', JSON.stringify(data))
				this.$emit('naviCallback', result.toMap())
			}
		},
		/**
		 * [可选实现] 组件被创建
		 */
		created() {

		},
		/**
		 * [可选实现] 对应平台的view载体即将被创建
		 */
		NVBeforeLoad() {

		},
		/**
		 * [必须实现] 创建原生View
		 */
		NVLoad() : UIView {
			// 使用 Swift 实现类
			this.naviImpl = PowAmapNaviImpl()
			this.naviImpl!.setUseGaodeTts(this.useGaodeTts)

			// 设置回调
			this.naviImpl!.onNaviCallback = (info: UTSJSONObject) => {
				let event = info.getString('event') ?? ''
				this.sendCallback(event, info)
			}

			return this.naviImpl!.naviView!
		},

		/**
		 * 原生View已创建
		 */
		NVLoaded() {
			let data = new UTSJSONObject()
			data.set('status', 'loaded')
			this.sendCallback('naviViewLoaded', data)
		},
		/**
		 * 原生View布局完成
		 */
		NVLayouted() {

		},
		/**
		 * 原生View将释放
		 */
		NVBeforeUnload() {
			pluginLog('导航组件即将释放')
			this.naviImpl?.destroy()
		},
		/**
		 * 原生View已释放
		 */
		NVUnloaded() {
			this.naviImpl = null
			UTSiOS.destroyInstance(this.$el)
			pluginLog(`pow-amap-navi 已销毁`);
		},
		/**
		 * 组件销毁
		 */
		unmounted() {
		}
	}
</script>

<style>

</style>
