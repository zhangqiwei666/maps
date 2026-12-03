<script setup>
import { ref } from 'vue'
import { onShow } from '@dcloudio/uni-app'

const nickname = ref('朋友')
onShow(() => {
  nickname.value = uni.getStorageSync('nickname') || '朋友'
})

function openSettings() {
  uni.navigateTo({ url: '/pages/map/index' })
}
</script>

<template>
  <view class="page">
    <view class="welcome">
      <text class="eyebrow">欢迎回来</text>
    </view>
    <view class="card">
      <text class="title">你的应用已就绪</text>
      <text class="muted">这是一个可以继续扩展的应用首页。你可以先设置昵称，让这里更有你的风格。</text>
      <button class="primary" @click="openSettings">前往设置</button>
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
