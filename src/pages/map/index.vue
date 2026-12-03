<script setup>
import { ref } from 'vue'

const nickname = ref(uni.getStorageSync('nickname') || '')

function save() {
  const value = nickname.value.trim()
  if (!value) {
    uni.showToast({ title: '请输入昵称', icon: 'none' })
    return
  }
  try {
    uni.setStorageSync('nickname', value)
    nickname.value = value
    uni.showToast({ title: '已保存', icon: 'success' })
  } catch {
    uni.showToast({ title: '保存失败，请重试', icon: 'none' })
  }
}
</script>

<template>
  <view class="page">
    高德导航开始
  </view>
</template>

<style scoped>
.label { display: block; margin: 32rpx 0 16rpx; font-weight: 600; }
.input { background: #f4f6fa; border-radius: 16rpx; height: 96rpx; padding: 0 24rpx; font-size: 30rpx; }
</style>
