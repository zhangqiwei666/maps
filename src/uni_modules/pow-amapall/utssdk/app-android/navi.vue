<template>
    <view>
    </view>
</template>

<script lang="uts">
    import { AMapNaviView } from 'com.amap.api.navi';
    import { NaviSetting } from 'com.amap.api.navi';
    import FrameLayout from 'android.widget.FrameLayout';
    import { pluginLog } from '../interface'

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

            // 货车路线规划
            calculateTruckRoute(params : string) {
                pluginLog('货车路线规划:', params)
                this.naviImpl?.calculateTruckRoute(params)
            },

            // 选中某条路线
            selectRoute(routeId : number) {
                pluginLog('选中路线:', routeId)
                this.naviImpl?.selectRoute(routeId.toLong())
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
            }
        },
        /**
         * [可选实现] 组件被创建，组件第一个生命周期
         */
        created() {

        },
        /**
         * [可选实现] 对应平台的view载体即将被创建，对应前端beforeMount
         */
        NVBeforeLoad() {
            // 初始化隐私合规
            NaviSetting.updatePrivacyShow(UTSAndroid.getUniActivity()!, true, true)
            NaviSetting.updatePrivacyAgree(UTSAndroid.getUniActivity()!, true)
        },
        /**
         * [必须实现] 创建原生View，必须定义返回值类型
         * 返回 FrameLayout 容器而不是直接返回 AMapNaviView，
         * 因为步行/骑行导航需要重新创建 NaviView，容器可以保持不变
         */
        NVLoad() : FrameLayout {
            pluginLog('navi.vue NVLoad 开始')
            pluginLog('navi.vue isTravelMode:', this.isTravelMode)
            pluginLog('navi.vue useGaodeTts:', this.useGaodeTts)
            // 使用 Kotlin 实现类
            this.naviImpl = new PowAmapNaviImpl(UTSAndroid.getUniActivity()!, this.isTravelMode, this.useGaodeTts)
            pluginLog('navi.vue naviImpl 创建完成:', this.naviImpl)

            // 设置回调
            this.naviImpl!.onNaviCallback = (info: string) => {
                let res = new Map<string, any>()
                res['detail'] = info
                this.$emit('naviCallback', res)
            }

            pluginLog('navi.vue containerView:', this.naviImpl!.containerView)
            return this.naviImpl!.containerView
        },
        NVLoaded() {
            pluginLog('navi.vue NVLoaded 开始')
            // AMapNaviView 需要调用 onResume 才能正常显示
            this.naviImpl?.onResume()
            pluginLog('navi.vue NVLoaded 完成')
        },
        NVLayouted() {

        },
        NVBeforeUnload() {
            pluginLog('导航组件即将释放')
            this.naviImpl?.destroy()
        },
        NVUnloaded() {
            this.naviImpl = null
            pluginLog(`pow-amap-navi 已销毁`);
        },
        unmounted() {

        },
        NVMeasure(size : UTSSize) : UTSSize {
            return size;
        }
    }
</script>

<style>

</style>
