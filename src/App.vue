<script>
export default {
  onLaunch() {
    console.log('应用启动')
  }
}
</script>

<style>
/* #ifndef APP-NVUE */
page {
  background: #f4f6fa;
  color: #16243b;
  font-family: -apple-system, BlinkMacSystemFont, 'Helvetica Neue', sans-serif;
  font-size: 28rpx;
}
view, text, input, button { box-sizing: border-box; }
button::after { border: 0; }
.page { padding: 40rpx 32rpx; padding-bottom: calc(40rpx + env(safe-area-inset-bottom)); }
.card { background: #fff; border-radius: 28rpx; padding: 36rpx; margin-bottom: 28rpx; }
.title { display: block; font-size: 40rpx; font-weight: 700; margin-bottom: 18rpx; }
.muted { color: #748198; line-height: 1.8; }
.primary { background: #2864ed; color: #fff; border-radius: 18rpx; font-size: 30rpx; margin-top: 32rpx; }
/* #endif */
</style>
