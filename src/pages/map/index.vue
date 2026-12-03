<script setup>
function openH5Map() {
  uni.navigateTo({ url: '/pages/H5Map/index' })
}
</script>

<template>
  <view class="page">
    <view class="card">
      <text class="title">高德原生导航</text>
      <text class="muted">此页面在 Android 中使用原生地图和导航组件，请运行包含 pow-amapall 插件的自定义基座或 APK。</text>
      <!-- #ifdef H5 -->
      <button class="primary" @click="openH5Map">打开 H5 地图</button>
      <!-- #endif -->
    </view>
  </view>
</template>
