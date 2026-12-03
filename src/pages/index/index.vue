<script setup>
import { ref } from 'vue'
import { onShow } from '@dcloudio/uni-app'

const nickname = ref('朋友')
onShow(() => {
  nickname.value = uni.getStorageSync('nickname') || '朋友'
})

function openMap() {
  uni.navigateTo({ url: '/pages/map/index' })
}
function openH5Map() {
  uni.navigateTo({ url: '/pages/H5Map/index' })
}
</script>

<template>
  <view class="page">
    <view class="welcome">
      <text class="eyebrow">欢迎回来</text>
    </view>
    <view class="card">
      <text class="title">你的应用已就绪</text>
      <text class="muted">进入高德地图，查看位置并开启驾车导航。</text>
      <button class="primary" @click="openMap">进入安卓地图</button>
      <button class="primary" @click="openH5Map">进入H5地图</button>
    </view>
    
  </view>
</template>

<style scoped>
.welcome { padding: 36rpx 8rpx 56rpx; }
.eyebrow { display: block; color: #2864ed; font-size: 26rpx; margin-bottom: 22rpx; }
.greeting { display: block; font-size: 56rpx; font-weight: 700; margin-bottom: 20rpx; }
.subtitle { color: #748198; font-size: 28rpx; }
.details { display: flex; align-items: center; justify-content: space-between; }
.label { font-weight: 600; }
.value { color: #748198; }
</style>
